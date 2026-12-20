import 'dart:math';

import 'package:drift/drift.dart';

import '../app_database.dart';
import '../enums.dart';
import '../tables/ai_jobs.dart';
import '../tables/papers.dart';

part 'ai_jobs_dao.g.dart';

/// AI queue persistence. Every status change is mirrored to
/// `papers.ai_status` in the same transaction, so the vault UI only needs to
/// watch papers.
///
/// Lifecycle: `pending → processing → done | failed | waitingQuota`.
/// A retryable failure goes back to `pending` with a backoff `nextAttemptAt`.
@DriftAccessor(tables: [AiJobs, Papers])
class AiJobsDao extends DatabaseAccessor<AppDatabase> with _$AiJobsDaoMixin {
  AiJobsDao(super.attachedDatabase);

  static const Duration baseBackoff = Duration(seconds: 30);
  static const Duration maxBackoff = Duration(hours: 6);
  static const int maxAttempts = 6;

  DateTime get _now => attachedDatabase.clock();

  /// Exponential backoff: 30s, 1m, 2m, 4m … capped at 6h.
  /// [attempts] = attempts made so far (≥1).
  static Duration backoffFor(int attempts) {
    final exp = max(0, attempts - 1);
    final ms = baseBackoff.inMilliseconds * pow(2, min(exp, 20));
    return Duration(milliseconds: min(ms.toInt(), maxBackoff.inMilliseconds));
  }

  /// Queues [paperId] for AI reading (idempotent: re-enqueue resets the job
  /// to pending with zero attempts).
  Future<void> enqueue(String paperId) {
    return transaction(() async {
      final now = _now;
      await into(aiJobs).insert(
        AiJobsCompanion.insert(
          paperId: paperId,
          createdAt: now,
          updatedAt: now,
        ),
        onConflict: DoUpdate(
          (_) => AiJobsCompanion(
            status: const Value(AiStatus.pending),
            attempts: const Value(0),
            nextAttemptAt: const Value(null),
            lastErrorCode: const Value(null),
            lastErrorMessage: const Value(null),
            updatedAt: Value(now),
          ),
          target: [aiJobs.paperId],
        ),
      );
      await _mirror(paperId, AiStatus.pending, now);
    });
  }

  /// Oldest pending job whose backoff has elapsed, or null.
  Future<AiJob?> nextRunnable() {
    final now = _now;
    return (select(aiJobs)
          ..where(
            (j) =>
                j.status.equalsValue(AiStatus.pending) &
                (j.nextAttemptAt.isNull() |
                    j.nextAttemptAt.isSmallerOrEqualValue(now)),
          )
          ..orderBy([
            (j) => OrderingTerm.asc(j.createdAt),
            (j) => OrderingTerm.asc(j.id),
          ])
          ..limit(1))
        .getSingleOrNull();
  }

  /// Earliest future `nextAttemptAt` among pending jobs — lets the worker
  /// schedule its next wake-up instead of polling.
  Future<DateTime?> nextWakeUp() async {
    final minExpr = aiJobs.nextAttemptAt.min();
    final row =
        await (selectOnly(aiJobs)
              ..addColumns([minExpr])
              ..where(aiJobs.status.equalsValue(AiStatus.pending)))
            .getSingle();
    return row.read(minExpr);
  }

  Future<AiJob?> getForPaper(String paperId) => (select(
    aiJobs,
  )..where((j) => j.paperId.equals(paperId))).getSingleOrNull();

  Stream<int> watchCount(AiStatus status) {
    final c = aiJobs.id.count();
    return (selectOnly(aiJobs)
          ..addColumns([c])
          ..where(aiJobs.status.equalsValue(status)))
        .watchSingle()
        .map((r) => r.read(c) ?? 0);
  }

  Future<void> markProcessing(int jobId, {String? model}) => _transition(
    jobId,
    AiStatus.processing,
    (job, now) => AiJobsCompanion(
      status: const Value(AiStatus.processing),
      attempts: Value(job.attempts + 1),
      modelUsed: model == null ? const Value.absent() : Value(model),
      updatedAt: Value(now),
    ),
  );

  Future<void> markDone(int jobId) => _transition(
    jobId,
    AiStatus.done,
    (job, now) => AiJobsCompanion(
      status: const Value(AiStatus.done),
      nextAttemptAt: const Value(null),
      lastErrorCode: const Value(null),
      lastErrorMessage: const Value(null),
      updatedAt: Value(now),
    ),
  );

  /// Records a failure. Retryable failures below [maxAttempts] go back to
  /// pending after [backoffFor]; otherwise the job is `failed` for good and
  /// the user is offered manual entry.
  Future<void> markFailed(
    int jobId, {
    required String code,
    String? message,
    bool retryable = true,
  }) async {
    final job = await (select(
      aiJobs,
    )..where((j) => j.id.equals(jobId))).getSingle();
    final giveUp = !retryable || job.attempts >= maxAttempts;
    final status = giveUp ? AiStatus.failed : AiStatus.pending;
    await _transition(
      jobId,
      status,
      (job, now) => AiJobsCompanion(
        status: Value(status),
        nextAttemptAt: Value(giveUp ? null : now.add(backoffFor(job.attempts))),
        lastErrorCode: Value(code),
        lastErrorMessage: Value(message),
        updatedAt: Value(now),
      ),
    );
  }

  /// Monthly quota exhausted: park until [releaseWaitingQuota].
  Future<void> markWaitingQuota(int jobId) => _transition(
    jobId,
    AiStatus.waitingQuota,
    (job, now) => AiJobsCompanion(
      status: const Value(AiStatus.waitingQuota),
      // The attempt didn't really happen — don't burn the retry budget.
      attempts: Value(max(0, job.attempts - 1)),
      lastErrorCode: const Value('quota'),
      updatedAt: Value(now),
    ),
  );

  /// New month or upgrade: every parked job becomes runnable. Returns count.
  Future<int> releaseWaitingQuota() => _bulkToPending(AiStatus.waitingQuota);

  /// App was killed mid-request: `processing` jobs are orphaned. Call once
  /// when the worker starts. Returns count.
  Future<int> resetStaleProcessing() => _bulkToPending(AiStatus.processing);

  /// User taps "try again" on a failed paper.
  Future<void> retryFailed(String paperId) => enqueue(paperId);

  // ── Internals ─────────────────────────────────────────────────────────────

  Future<void> _transition(
    int jobId,
    AiStatus status,
    AiJobsCompanion Function(AiJob job, DateTime now) changes,
  ) {
    return transaction(() async {
      final job = await (select(
        aiJobs,
      )..where((j) => j.id.equals(jobId))).getSingle();
      final now = _now;
      await (update(
        aiJobs,
      )..where((j) => j.id.equals(jobId))).write(changes(job, now));
      await _mirror(job.paperId, status, now);
    });
  }

  Future<int> _bulkToPending(AiStatus from) {
    return transaction(() async {
      final now = _now;
      final jobs = await (select(
        aiJobs,
      )..where((j) => j.status.equalsValue(from))).get();
      if (jobs.isEmpty) return 0;
      final ids = jobs.map((j) => j.id).toList();
      final paperIds = jobs.map((j) => j.paperId).toList();
      await (update(aiJobs)..where((j) => j.id.isIn(ids))).write(
        AiJobsCompanion(
          status: const Value(AiStatus.pending),
          nextAttemptAt: const Value(null),
          updatedAt: Value(now),
        ),
      );
      // ai_status is device-local state: don't bump papers.updatedAt (sync).
      await (update(papers)..where((p) => p.id.isIn(paperIds))).write(
        const PapersCompanion(aiStatus: Value(AiStatus.pending)),
      );
      return jobs.length;
    });
  }

  Future<void> _mirror(String paperId, AiStatus status, DateTime now) =>
      (update(papers)..where((p) => p.id.equals(paperId))).write(
        PapersCompanion(aiStatus: Value(status)),
      );
}
