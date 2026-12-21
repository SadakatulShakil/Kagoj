import 'dart:io';

import 'package:drift/drift.dart';

import '../../../core/ai/ai_client.dart';
import '../../../core/ai/ai_image_preparer.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/error/error_reporter.dart';
import '../../../core/services/file_storage_service.dart';
import '../../../database/app_database.dart';
import '../../../database/enums.dart';

/// What happened to one claimed job. [stopsDrain]: the next job would fail
/// the same way (offline, AI off, quota), so the runner stops.
enum AiJobOutcome {
  /// Nothing runnable.
  empty(stopsDrain: true),
  done,

  /// Retryable failure: back to pending with backoff (or `failed` after
  /// the last attempt).
  retryLater,

  /// Non-retryable: `failed`, the user is offered manual entry.
  failed,

  /// Paper was deleted meanwhile; job dropped.
  dropped,

  /// Service quota (daily neurons / rate limit): this job waits.
  waitingService(stopsDrain: true),

  /// User's monthly quota: every pending job waits until the 1st.
  waitingUser(stopsDrain: true),

  /// Offline or AI switched off: back to pending, attempt not counted.
  deferred(stopsDrain: true);

  const AiJobOutcome({this.stopsDrain = false});
  final bool stopsDrain;
}

/// Processes one AI job: claim → downscale → [AiClient] → write results or
/// map the failure onto the job's state. Pure Dart (no GetX), so the UI
/// isolate and the WorkManager isolate share it.
class AiJobProcessor {
  AiJobProcessor({
    required this.db,
    required this.client,
    required this.storage,
    required this.locale,
    required this.tempDir,
    this.preparer = const AiImagePreparer(),
    this.imageLongSide = _defaultLongSideFn,
    this.imageTargetBytes = _defaultTargetFn,
    this.maxPages = 1,
  });

  static const _defaultLongSide = 1024;
  static const _defaultTargetBytes = 150 * 1024;

  /// Wait for a service quota error that came without `retryAt`.
  static const serviceQuotaWait = Duration(hours: 1);

  /// Re-check interval while AI is switched off (kill switch).
  static const aiDisabledWait = Duration(hours: 1);

  final AppDatabase db;
  final AiClient client;
  final FileStorageService storage;
  final String Function() locale;
  final Future<Directory> Function() tempDir;
  final AiImagePreparer preparer;
  final int Function() imageLongSide;
  final int Function() imageTargetBytes;
  final int maxPages;

  static int _defaultLongSideFn() => _defaultLongSide;
  static int _defaultTargetFn() => _defaultTargetBytes;

  /// Claims the next runnable job and runs it.
  Future<AiJobOutcome> processNext() async {
    final job = await db.aiJobsDao.claimNext();
    if (job == null) return AiJobOutcome.empty;
    try {
      return await _process(job);
    } catch (e, s) {
      // Last line of defence: a bug must not leave the job `processing`.
      ErrorReporter.recordNonFatal(e, s, 'AiJobProcessor');
      await db.aiJobsDao.markFailed(
        job.id,
        code: 'unknown',
        message: '$e'.substring(0, '$e'.length.clamp(0, 300)),
      );
      return AiJobOutcome.retryLater;
    }
  }

  Future<AiJobOutcome> _process(AiJob job) async {
    final paper = await db.papersDao.getPaper(job.paperId);
    if (paper == null || paper.isDeleted) {
      await db.aiJobsDao.cancel(job.paperId);
      return AiJobOutcome.dropped;
    }

    final List<AiImage> images;
    try {
      images = await preparer.prepare(
        _sourcePaths(paper),
        workDir: await tempDir(),
        longSide: imageLongSide(),
        targetBytes: imageTargetBytes(),
        maxPages: maxPages,
      );
    } on AppException catch (e) {
      // Missing/corrupt file: retrying won't bring it back.
      await db.aiJobsDao.markFailed(
        job.id,
        code: 'image',
        message: e.toString(),
        retryable: false,
      );
      return AiJobOutcome.failed;
    }

    final result = await client.readPaper(
      AiReadRequest(paperId: paper.id, images: images, locale: locale()),
    );
    return result.when(
      success: (read) => _applySuccess(job, read),
      failure: (error) => _applyFailure(job, error),
    );
  }

  List<String> _sourcePaths(Paper paper) {
    if (paper.mimeType == 'application/pdf') {
      return [storage.absolute(paper.filePath)];
    }
    final pages = paper.pageCount.clamp(1, maxPages);
    return [
      for (var i = 1; i <= pages; i++)
        storage.absolute(FileStorageService.pageRel(paper.id, i)),
    ];
  }

  Future<AiJobOutcome> _applySuccess(AiJob job, AiReadResult read) async {
    await db.transaction(() async {
      await db.papersDao.applyAiRead(
        job.paperId,
        type: read.paperType,
        title: read.title,
        summary: read.summary,
        fields: [
          for (final (i, f) in read.fields.indexed)
            PaperFieldsCompanion(
              key: Value(f.key),
              label: Value(f.label),
              value: Value(f.value),
              valueType: Value(f.valueType),
              confidence: Value(f.confidence),
              sortOrder: Value(i),
            ),
        ],
        amountPoisha: amountPoishaOf(read.fields),
        documentDate: documentDateOf(read.fields),
      );
      await db.remindersDao.replaceAiReminders(job.paperId, [
        for (final r in read.reminders)
          (title: r.title, dueDate: r.date, repeat: r.repeat),
      ]);
      await db.quotaDao.consume(job.paperId);
      await db.aiJobsDao.markDone(job.id, model: read.model);
    });
    return AiJobOutcome.done;
  }

  Future<AiJobOutcome> _applyFailure(AiJob job, AppException error) async {
    final dao = db.aiJobsDao;
    final now = db.clock();
    final message = error.toString();
    switch (error) {
      case QuotaExceededException(isUserQuota: true, :final retryAt):
        await dao.markWaitingQuota(job.id, until: retryAt, code: 'quota_user');
        await dao.parkAllPending(until: retryAt);
        return AiJobOutcome.waitingUser;
      case QuotaExceededException(:final retryAt):
        await dao.markWaitingQuota(
          job.id,
          until: retryAt ?? now.add(serviceQuotaWait),
          code: 'quota_service',
        );
        return AiJobOutcome.waitingService;
      case OfflineException():
        await dao.defer(job.id, code: 'offline');
        return AiJobOutcome.deferred;
      case AiDisabledException():
        await dao.defer(
          job.id,
          until: now.add(aiDisabledWait),
          code: 'ai_disabled',
        );
        return AiJobOutcome.deferred;
      case AiSafetyBlockedException() || ValidationException():
        await dao.markFailed(
          job.id,
          code: error is AiSafetyBlockedException ? 'safety' : 'rejected',
          message: message,
          retryable: false,
        );
        return AiJobOutcome.failed;
      default:
        await dao.markFailed(
          job.id,
          code: switch (error) {
            InvalidAiResponseException() => 'invalid_json',
            AuthException() => 'auth',
            NetworkException() => 'network',
            _ => 'unknown',
          },
          message: message,
        );
        final after = await dao.getForPaper(job.paperId);
        return after?.status == AiStatus.failed
            ? AiJobOutcome.failed
            : AiJobOutcome.retryLater;
    }
  }

  // ── Field → paper column helpers ─────────────────────────────────────────

  static const _amountKeys = [
    'total_amount',
    'amount',
    'total',
    'payable_amount',
    'amount_due',
  ];
  static const _dateKeys = [
    'issue_date',
    'bill_date',
    'document_date',
    'invoice_date',
    'date',
  ];

  /// Total in poisha from the best amount field, or null.
  static int? amountPoishaOf(List<AiField> fields) {
    final amounts = fields.where((f) => f.valueType == FieldValueType.amount);
    AiField? pick;
    for (final key in _amountKeys) {
      pick = amounts.where((f) => f.key == key).firstOrNull;
      if (pick != null) break;
    }
    pick ??= amounts.firstOrNull;
    if (pick == null) return null;
    final v = double.tryParse(pick.value.replaceAll(',', ''));
    if (v == null || v < 0 || v > 1e12) return null;
    return (v * 100).round();
  }

  /// The paper's own date (issue/bill date), or null.
  static DateTime? documentDateOf(List<AiField> fields) {
    final dates = fields.where((f) => f.valueType == FieldValueType.date);
    for (final key in _dateKeys) {
      final f = dates.where((f) => f.key == key).firstOrNull;
      final d = f == null ? null : DateTime.tryParse(f.value);
      if (d != null) return DateTime(d.year, d.month, d.day);
    }
    return null;
  }
}
