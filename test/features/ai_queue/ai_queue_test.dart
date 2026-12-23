import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/ai/ai_client.dart';
import 'package:kagoj/core/ai/ai_image_preparer.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/error/result.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/services/image_processor.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/ai_queue/data/ai_job_processor.dart';
import 'package:kagoj/features/ai_queue/data/ai_queue_runner.dart';

import '../../database/test_db.dart';

/// Copies instead of compressing.
class _CopyProcessor extends ImageProcessor {
  @override
  Future<void> compressTo(
    String source,
    String dest, {
    required int longSide,
    required int quality,
  }) => File(source).copy(dest);
}

/// Answers from a queue of scripted results; records requests.
class _FakeAiClient implements AiClient {
  final responses = <Result<AiReadResult> Function()>[];
  final requests = <AiReadRequest>[];
  Completer<void>? gate;

  @override
  Future<Result<AiAskResult>> askPapers(AiAskRequest request) =>
      throw UnimplementedError();

  @override
  Future<Result<AiReadResult>> readPaper(AiReadRequest request) async {
    requests.add(request);
    await gate?.future;
    return responses.isEmpty
        ? Result.success(_read())
        : responses.removeAt(0)();
  }
}

AiReadResult _read({String title = 'DESCO বিল'}) => AiReadResult(
  paperType: PaperType.bill,
  title: title,
  summary: 'বিদ্যুৎ বিল',
  language: 'bn',
  fields: const [
    AiField(
      key: 'due_date',
      label: 'শেষ তারিখ',
      value: '2026-12-28',
      valueType: FieldValueType.date,
      confidence: 0.9,
    ),
    AiField(
      key: 'amount',
      label: 'মোট',
      value: '1,450.50',
      valueType: FieldValueType.amount,
      confidence: 0.8,
    ),
    AiField(
      key: 'bill_date',
      label: 'বিলের তারিখ',
      value: '2026-12-01',
      valueType: FieldValueType.date,
      confidence: 0.8,
    ),
  ],
  reminders: [
    AiReminder(
      title: 'বিল দিন',
      date: DateTime(2026, 12, 28),
      repeat: ReminderRepeat.monthly,
    ),
  ],
  model: '@cf/google/gemma-4-26b-a4b-it',
  provider: 'workers-ai',
  promptVersion: 'read_paper.v1',
);

void main() {
  late TestClock clock;
  late AppDatabase db;
  late Directory tmp;
  late _FakeAiClient client;
  late AiJobProcessor processor;
  final storage = FileStorageService();

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    tmp = await Directory.systemTemp.createTemp('ai_queue_test');
    storage.initForTest(tmp.path);
    client = _FakeAiClient();
    processor = AiJobProcessor(
      db: db,
      client: client,
      storage: storage,
      locale: () => 'bn',
      tempDir: () async => tmp,
      preparer: AiImagePreparer(images: _CopyProcessor()),
    );
  });
  tearDown(() async {
    await db.close();
    await tmp.delete(recursive: true);
  });

  /// A captured image paper with its page file on disk, queued.
  Future<String> queuedPaper({String title = ''}) async {
    final id = await db.papersDao.createPaper(
      PapersCompanion(title: Value(title), filePath: const Value('x')),
    );
    final rel = FileStorageService.pageRel(id, 1);
    await db.papersDao.updatePaper(id, PapersCompanion(filePath: Value(rel)));
    await storage.createPaperDir(id);
    await File(storage.absolute(rel)).writeAsBytes([0xFF, 0xD8, 0xFF, 1]);
    await db.aiJobsDao.enqueue(id);
    clock.advance(const Duration(seconds: 1));
    return id;
  }

  Future<AiJob> job(String id) async => (await db.aiJobsDao.getForPaper(id))!;
  Future<Paper> paper(String id) async => (await db.papersDao.getPaper(id))!;

  group('AiJobProcessor', () {
    test('success writes paper, fields, reminders, quota → done', () async {
      final id = await queuedPaper();

      expect(await processor.processNext(), AiJobOutcome.done);

      expect(client.requests.single.paperId, id);
      expect(client.requests.single.images.single.bytes, [0xFF, 0xD8, 0xFF, 1]);
      final p = await paper(id);
      expect(p.aiStatus, AiStatus.done);
      expect(p.type, PaperType.bill);
      expect(p.title, 'DESCO বিল');
      expect(p.amountPoisha, 145050);
      expect(p.documentDate, DateTime(2026, 12, 1));
      expect((await db.papersDao.getFields(id)).map((f) => f.key), [
        'due_date',
        'amount',
        'bill_date',
      ]);
      final reminders = await db.remindersDao.allActive();
      expect(reminders.single.source, ReminderSource.ai);
      expect(await db.quotaDao.usedThisMonth(), 1);
      final j = await job(id);
      expect(j.modelUsed, '@cf/google/gemma-4-26b-a4b-it');
      expect(j.attempts, 1);
    });

    test('user quota parks this and every pending job until retryAt', () async {
      final a = await queuedPaper();
      final b = await queuedPaper();
      final retryAt = DateTime(2026, 12, 31, 18);
      client.responses.add(
        () => Result.failure(
          QuotaExceededException(isUserQuota: true, retryAt: retryAt),
        ),
      );

      expect(await processor.processNext(), AiJobOutcome.waitingUser);
      for (final id in [a, b]) {
        expect((await paper(id)).aiStatus, AiStatus.waitingQuota);
        expect((await job(id)).nextAttemptAt, retryAt);
      }
      expect((await job(a)).attempts, 0, reason: 'no attempt burnt');
      expect(await processor.processNext(), AiJobOutcome.empty);
    });

    test('service quota (daily neurons) parks only this job', () async {
      final a = await queuedPaper();
      await queuedPaper();
      client.responses.add(
        () => const Result.failure(QuotaExceededException()),
      );

      expect(await processor.processNext(), AiJobOutcome.waitingService);
      expect((await job(a)).status, AiStatus.waitingQuota);
      expect(
        (await job(a)).nextAttemptAt,
        clock.now.add(AiJobProcessor.serviceQuotaWait),
      );
      expect(await db.aiJobsDao.nextRunnable(), isNotNull);
    });

    test('offline defers without using an attempt', () async {
      final a = await queuedPaper();
      client.responses.add(() => const Result.failure(OfflineException()));
      expect(await processor.processNext(), AiJobOutcome.deferred);
      final j = await job(a);
      expect(j.status, AiStatus.pending);
      expect(j.attempts, 0);
    });

    test('AI switched off defers for an hour', () async {
      final a = await queuedPaper();
      client.responses.add(() => const Result.failure(AiDisabledException()));
      expect(await processor.processNext(), AiJobOutcome.deferred);
      expect(
        (await job(a)).nextAttemptAt,
        clock.now.add(AiJobProcessor.aiDisabledWait),
      );
    });

    test('network error backs off, then succeeds on the next try', () async {
      final a = await queuedPaper();
      client.responses.add(() => const Result.failure(NetworkException()));
      expect(await processor.processNext(), AiJobOutcome.retryLater);
      final j = await job(a);
      expect(j.status, AiStatus.pending);
      expect(j.lastErrorCode, 'network');
      expect(j.nextAttemptAt, clock.now.add(const Duration(seconds: 30)));
      expect(await processor.processNext(), AiJobOutcome.empty);

      clock.advance(const Duration(seconds: 30));
      expect(await processor.processNext(), AiJobOutcome.done);
    });

    test('safety block fails at once → manual entry', () async {
      final a = await queuedPaper();
      client.responses.add(
        () => const Result.failure(AiSafetyBlockedException()),
      );
      expect(await processor.processNext(), AiJobOutcome.failed);
      expect((await paper(a)).aiStatus, AiStatus.failed);
      expect((await job(a)).lastErrorCode, 'safety');
    });

    test('invalid JSON fails for good after the last attempt', () async {
      final a = await queuedPaper();
      for (var i = 0; i < 10; i++) {
        client.responses.add(
          () => const Result.failure(InvalidAiResponseException()),
        );
      }
      AiJobOutcome? last;
      for (var i = 0; i < 6; i++) {
        last = await processor.processNext();
        clock.advance(const Duration(hours: 7));
      }
      expect(last, AiJobOutcome.failed);
      expect((await paper(a)).aiStatus, AiStatus.failed);
      expect(client.requests, hasLength(6));
    });

    test('missing image file fails without calling AI', () async {
      final a = await queuedPaper();
      await File(storage.absolute(FileStorageService.pageRel(a, 1))).delete();
      expect(await processor.processNext(), AiJobOutcome.failed);
      expect(client.requests, isEmpty);
      expect((await job(a)).lastErrorCode, 'image');
    });

    test('deleted paper: job dropped', () async {
      final a = await queuedPaper();
      await db.customStatement(
        'UPDATE papers SET is_deleted = 1 WHERE id = ?',
        [a],
      );
      expect(await processor.processNext(), AiJobOutcome.dropped);
      expect(await db.aiJobsDao.getForPaper(a), isNull);
    });

    test('amount and date helpers', () {
      expect(AiJobProcessor.amountPoishaOf(_read().fields), 145050);
      expect(AiJobProcessor.amountPoishaOf(const []), isNull);
      expect(
        AiJobProcessor.documentDateOf(_read().fields),
        DateTime(2026, 12, 1),
      );
    });
  });

  group('AiQueueRunner', () {
    test('drains everything runnable, oldest first', () async {
      final a = await queuedPaper(title: 'a');
      final b = await queuedPaper(title: 'b');
      final runner = AiQueueRunner(db: db, processor: processor);

      final r = await runner.drain();
      expect(r.doneCount, 2);
      expect(client.requests.map((q) => q.paperId), [a, b]);
      expect(r.hasWork, isFalse);
    });

    test('stops on user quota and reports the release time', () async {
      await queuedPaper();
      await queuedPaper();
      final retryAt = DateTime(2026, 12, 31, 18);
      client.responses.add(
        () => Result.failure(
          QuotaExceededException(isUserQuota: true, retryAt: retryAt),
        ),
      );
      final r = await AiQueueRunner(db: db, processor: processor).drain();
      expect(r.outcomes, [AiJobOutcome.waitingUser]);
      expect(r.runnableNow, isFalse);
      expect(r.nextWakeUp, retryAt);
    });

    test('releases due quota-parked jobs at the start of a drain', () async {
      final a = await queuedPaper();
      final j = (await db.aiJobsDao.claimNext())!;
      await db.aiJobsDao.markWaitingQuota(
        j.id,
        until: clock.now.add(const Duration(hours: 1)),
      );
      final runner = AiQueueRunner(db: db, processor: processor);
      expect((await runner.drain()).outcomes, isEmpty);

      clock.advance(const Duration(hours: 1));
      expect((await runner.drain()).doneCount, 1);
      expect((await paper(a)).aiStatus, AiStatus.done);
    });

    test('backoff → next wake-up is reported', () async {
      await queuedPaper();
      client.responses.add(() => const Result.failure(NetworkException()));
      final r = await AiQueueRunner(db: db, processor: processor).drain();
      expect(r.outcomes, [AiJobOutcome.retryLater]);
      expect(r.nextWakeUp, clock.now.add(const Duration(seconds: 30)));
    });

    test('a second drain call joins the running one', () async {
      await queuedPaper();
      client.gate = Completer<void>();
      final runner = AiQueueRunner(db: db, processor: processor);
      final first = runner.drain();
      final second = runner.drain();
      expect(runner.isRunning, isTrue);
      client.gate!.complete();
      expect(identical(await first, await second), isTrue);
      expect(client.requests, hasLength(1));
    });

    test('maxJobs limits a drain and leaves work runnable', () async {
      await queuedPaper();
      await queuedPaper();
      final r = await AiQueueRunner(
        db: db,
        processor: processor,
      ).drain(maxJobs: 1);
      expect(r.doneCount, 1);
      expect(r.runnableNow, isTrue);
    });
  });
}
