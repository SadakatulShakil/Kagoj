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

  /// Earliest `nextAttemptAt` among pending jobs and quota-parked jobs with
  /// a release time — lets the worker schedule its next wake-up instead of
  /// polling.
  Future<DateTime?> nextWakeUp() async {
    final minExpr = aiJobs.nextAttemptAt.min();
    final row =
        await (selectOnly(aiJobs)
              ..addColumns([minExpr])
              ..where(
                aiJobs.status.isInValues([
                  AiStatus.pending,
                  AiStatus.waitingQuota,
                ]),
              ))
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

  Future<void> markDone(int jobId, {String? model}) => _transition(
    jobId,
    AiStatus.done,
    (job, now) => AiJobsCompanion(
      status: const Value(AiStatus.done),
      modelUsed: model == null ? const Value.absent() : Value(model),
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

  /// Quota exhausted (user's monthly or the service's daily): park the job
  /// until [until] (the server's `retryAt`). [releaseDueWaitingQuota] resumes
  /// it once that time passes; with no [until] only [releaseWaitingQuota]
  /// (new month / upgrade) does.
  Future<void> markWaitingQuota(
    int jobId, {
    DateTime? until,
    String code = 'quota',
  }) => _transition(
    jobId,
    AiStatus.waitingQuota,
    (job, now) => AiJobsCompanion(
      status: const Value(AiStatus.waitingQuota),
      // The attempt didn't really happen — don't burn the retry budget.
      attempts: Value(max(0, job.attempts - 1)),
      nextAttemptAt: Value(until),
      lastErrorCode: Value(code),
      updatedAt: Value(now),
    ),
  );

  /// The user's monthly quota is used up: every other pending job would get
  /// the same answer, so park them all until [until]. Returns count.
  Future<int> parkAllPending({DateTime? until, String code = 'quota_user'}) {
    return transaction(() async {
      final now = _now;
      final jobs = await (select(
        aiJobs,
      )..where((j) => j.status.equalsValue(AiStatus.pending))).get();
      if (jobs.isEmpty) return 0;
      await (update(
        aiJobs,
      )..where((j) => j.id.isIn(jobs.map((j) => j.id)))).write(
        AiJobsCompanion(
          status: const Value(AiStatus.waitingQuota),
          nextAttemptAt: Value(until),
          lastErrorCode: Value(code),
          updatedAt: Value(now),
        ),
      );
      await _mirrorAll(jobs.map((j) => j.paperId), AiStatus.waitingQuota);
      return jobs.length;
    });
  }

  /// Puts a claimed job back to pending without using an attempt (offline,
  /// AI switched off): it wasn't the paper's fault.
  Future<void> defer(int jobId, {DateTime? until, required String code}) =>
      _transition(
        jobId,
        AiStatus.pending,
        (job, now) => AiJobsCompanion(
          status: const Value(AiStatus.pending),
          attempts: Value(max(0, job.attempts - 1)),
          nextAttemptAt: Value(until),
          lastErrorCode: Value(code),
          updatedAt: Value(now),
        ),
      );

  /// Jobs parked because the user's monthly AI limit is used (not the
  /// service's daily one) — what an upgrade would read right away.
  Stream<int> watchUserQuotaWaiting() {
    final count = aiJobs.id.count();
    final q = selectOnly(aiJobs)
      ..addColumns([count])
      ..where(
        aiJobs.status.equalsValue(AiStatus.waitingQuota) &
            aiJobs.lastErrorCode.equals('quota_user'),
      );
    return q.watchSingle().map((r) => r.read(count) ?? 0);
  }

  /// New month or upgrade: every parked job becomes runnable. Returns count.
  Future<int> releaseWaitingQuota() =>
      _bulkToPending((j) => j.status.equalsValue(AiStatus.waitingQuota));

  /// Parked jobs whose `retryAt` has passed become runnable. Returns count.
  Future<int> releaseDueWaitingQuota() {
    final now = _now;
    return _bulkToPending(
      (j) =>
          j.status.equalsValue(AiStatus.waitingQuota) &
          j.nextAttemptAt.isNotNull() &
          j.nextAttemptAt.isSmallerOrEqualValue(now),
    );
  }

  /// A process died mid-request: its `processing` jobs are orphaned. Only
  /// jobs untouched for [olderThan] are reset, so a job another isolate
  /// (UI vs WorkManager) is working on right now is left alone. Returns count.
  Future<int> resetStaleProcessing({
    Duration olderThan = const Duration(minutes: 3),
  }) {
    final cutoff = _now.subtract(olderThan);
    return _bulkToPending(
      (j) =>
          j.status.equalsValue(AiStatus.processing) &
          j.updatedAt.isSmallerOrEqualValue(cutoff),
    );
  }

  /// Atomically takes the oldest runnable job: the UPDATE only succeeds
  /// while the job is still `pending`, so two isolates (separate SQLite
  /// connections) never process the same job. Returns the claimed job
  /// (status processing, attempts + 1) or null when nothing is runnable.
  Future<AiJob?> claimNext() async {
    for (var tries = 0; tries < 5; tries++) {
      final candidate = await nextRunnable();
      if (candidate == null) return null;
      final claimed = await transaction(() async {
        final now = _now;
        final n =
            await (update(aiJobs)..where(
                  (j) =>
                      j.id.equals(candidate.id) &
                      j.status.equalsValue(AiStatus.pending),
                ))
                .write(
                  AiJobsCompanion.custom(
                    status: Constant(AiStatus.processing.name),
                    attempts: aiJobs.attempts + const Constant(1),
                    updatedAt: Variable(now),
                  ),
                );
        if (n == 0) return null;
        await _mirror(candidate.paperId, AiStatus.processing, now);
        return (select(
          aiJobs,
        )..where((j) => j.id.equals(candidate.id))).getSingle();
      });
      if (claimed != null) return claimed;
      // Lost the race to another isolate: try the next one.
    }
    return null;
  }

  /// The user typed the details in: drop the job and mark the paper as not
  /// AI-read (`none`), so nothing retries over the manual entry.
  Future<void> cancel(String paperId) {
    return transaction(() async {
      await (delete(aiJobs)..where((j) => j.paperId.equals(paperId))).go();
      await _mirror(paperId, AiStatus.none, _now);
    });
  }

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

  Future<int> _bulkToPending(Expression<bool> Function($AiJobsTable) filter) {
    return transaction(() async {
      final now = _now;
      final jobs = await (select(aiJobs)..where(filter)).get();
      if (jobs.isEmpty) return 0;
      final ids = jobs.map((j) => j.id).toList();
      await (update(aiJobs)..where((j) => j.id.isIn(ids))).write(
        AiJobsCompanion(
          status: const Value(AiStatus.pending),
          nextAttemptAt: const Value(null),
          updatedAt: Value(now),
        ),
      );
      await _mirrorAll(jobs.map((j) => j.paperId), AiStatus.pending);
      return jobs.length;
    });
  }

  // ai_status is device-local state: don't bump papers.updatedAt (sync).
  Future<void> _mirrorAll(Iterable<String> paperIds, AiStatus status) =>
      (update(papers)..where((p) => p.id.isIn(paperIds))).write(
        PapersCompanion(aiStatus: Value(status)),
      );

  Future<void> _mirror(String paperId, AiStatus status, DateTime now) =>
      (update(papers)..where((p) => p.id.equals(paperId))).write(
        PapersCompanion(aiStatus: Value(status)),
      );
}
