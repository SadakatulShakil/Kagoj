import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/daos/ai_jobs_dao.dart';
import 'package:kagoj/database/enums.dart';

import 'test_db.dart';

void main() {
  late TestClock clock;
  late AppDatabase db;

  setUp(() {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
  });
  tearDown(() => db.close());

  Future<String> newPaper([String title = 'p']) =>
      db.papersDao.createPaper(samplePaper(title: title));

  Future<AiStatus> paperStatus(String id) async =>
      (await db.papersDao.getPaper(id))!.aiStatus;

  test(
    'enqueue creates a pending job and mirrors status to the paper',
    () async {
      final id = await newPaper();
      await db.aiJobsDao.enqueue(id);

      final job = await db.aiJobsDao.getForPaper(id);
      expect(job!.status, AiStatus.pending);
      expect(job.attempts, 0);
      expect(await paperStatus(id), AiStatus.pending);
    },
  );

  test('enqueue is idempotent and resets a failed job', () async {
    final id = await newPaper();
    await db.aiJobsDao.enqueue(id);
    final job = (await db.aiJobsDao.nextRunnable())!;
    await db.aiJobsDao.markProcessing(job.id);
    await db.aiJobsDao.markFailed(job.id, code: 'safety', retryable: false);
    expect(await paperStatus(id), AiStatus.failed);

    await db.aiJobsDao.retryFailed(id);
    final again = (await db.aiJobsDao.getForPaper(id))!;
    expect(again.id, job.id);
    expect(again.status, AiStatus.pending);
    expect(again.attempts, 0);
    expect(again.lastErrorCode, isNull);
  });

  test('happy path: pending → processing → done', () async {
    final id = await newPaper();
    await db.aiJobsDao.enqueue(id);
    final job = (await db.aiJobsDao.nextRunnable())!;

    await db.aiJobsDao.markProcessing(job.id, model: 'gemini-flash-lite');
    expect(await paperStatus(id), AiStatus.processing);
    expect(
      await db.aiJobsDao.nextRunnable(),
      isNull,
      reason: 'processing is not runnable',
    );

    await db.aiJobsDao.markDone(job.id);
    final done = (await db.aiJobsDao.getForPaper(id))!;
    expect(done.status, AiStatus.done);
    expect(done.attempts, 1);
    expect(done.modelUsed, 'gemini-flash-lite');
    expect(await paperStatus(id), AiStatus.done);
  });

  test('retryable failure backs off exponentially, then gives up', () async {
    final id = await newPaper();
    await db.aiJobsDao.enqueue(id);

    for (var attempt = 1; attempt <= AiJobsDao.maxAttempts; attempt++) {
      final job = (await db.aiJobsDao.nextRunnable())!;
      await db.aiJobsDao.markProcessing(job.id);
      await db.aiJobsDao.markFailed(job.id, code: 'network');

      final after = (await db.aiJobsDao.getForPaper(id))!;
      if (attempt < AiJobsDao.maxAttempts) {
        expect(after.status, AiStatus.pending);
        expect(
          after.nextAttemptAt,
          clock.now.add(AiJobsDao.backoffFor(attempt)),
        );
        expect(
          await db.aiJobsDao.nextRunnable(),
          isNull,
          reason: 'still backing off',
        );
        expect(await db.aiJobsDao.nextWakeUp(), after.nextAttemptAt);
        clock.now = after.nextAttemptAt!;
      } else {
        expect(after.status, AiStatus.failed);
        expect(after.nextAttemptAt, isNull);
        expect(await paperStatus(id), AiStatus.failed);
      }
    }
  });

  test('backoffFor doubles from 30s and caps at 6h', () {
    expect(AiJobsDao.backoffFor(1), const Duration(seconds: 30));
    expect(AiJobsDao.backoffFor(2), const Duration(minutes: 1));
    expect(AiJobsDao.backoffFor(3), const Duration(minutes: 2));
    expect(AiJobsDao.backoffFor(50), AiJobsDao.maxBackoff);
  });

  test('nextRunnable returns the oldest runnable job first', () async {
    final a = await newPaper('a');
    final b = await newPaper('b');
    await db.aiJobsDao.enqueue(b);
    clock.advance(const Duration(seconds: 1));
    await db.aiJobsDao.enqueue(a);

    expect((await db.aiJobsDao.nextRunnable())!.paperId, b);
  });

  test(
    'waitingQuota parks jobs without burning attempts; release resumes them',
    () async {
      final id = await newPaper();
      await db.aiJobsDao.enqueue(id);
      final job = (await db.aiJobsDao.nextRunnable())!;
      await db.aiJobsDao.markProcessing(job.id);
      await db.aiJobsDao.markWaitingQuota(job.id);

      final parked = (await db.aiJobsDao.getForPaper(id))!;
      expect(parked.status, AiStatus.waitingQuota);
      expect(parked.attempts, 0);
      expect(await paperStatus(id), AiStatus.waitingQuota);
      expect(await db.aiJobsDao.nextRunnable(), isNull);

      expect(await db.aiJobsDao.releaseWaitingQuota(), 1);
      expect(await paperStatus(id), AiStatus.pending);
      expect((await db.aiJobsDao.nextRunnable())!.id, job.id);
    },
  );

  test('resetStaleProcessing recovers jobs orphaned by an app kill', () async {
    final id = await newPaper();
    await db.aiJobsDao.enqueue(id);
    await db.aiJobsDao.markProcessing((await db.aiJobsDao.nextRunnable())!.id);

    expect(await db.aiJobsDao.resetStaleProcessing(), 1);
    expect((await db.aiJobsDao.getForPaper(id))!.status, AiStatus.pending);
    expect(await db.aiJobsDao.resetStaleProcessing(), 0);
  });

  test('watchCount reports pending jobs', () async {
    await db.aiJobsDao.enqueue(await newPaper('a'));
    await db.aiJobsDao.enqueue(await newPaper('b'));
    expect(await db.aiJobsDao.watchCount(AiStatus.pending).first, 2);
  });
}
