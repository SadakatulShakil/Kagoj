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

    // Fresh: another isolate may be working on it right now.
    expect(await db.aiJobsDao.resetStaleProcessing(), 0);
    clock.advance(const Duration(minutes: 3));
    expect(await db.aiJobsDao.resetStaleProcessing(), 1);
    expect((await db.aiJobsDao.getForPaper(id))!.status, AiStatus.pending);
    expect(await db.aiJobsDao.resetStaleProcessing(), 0);
  });

  group('queue runner support', () {
    test('claimNext takes the oldest runnable job exactly once', () async {
      final a = await newPaper('a');
      final b = await newPaper('b');
      await db.aiJobsDao.enqueue(a);
      clock.advance(const Duration(seconds: 1));
      await db.aiJobsDao.enqueue(b);

      final first = (await db.aiJobsDao.claimNext())!;
      expect(first.paperId, a);
      expect(first.status, AiStatus.processing);
      expect(first.attempts, 1);
      expect(await paperStatus(a), AiStatus.processing);

      expect((await db.aiJobsDao.claimNext())!.paperId, b);
      expect(await db.aiJobsDao.claimNext(), isNull);
    });

    test('a job another connection already claimed is skipped', () async {
      final a = await newPaper('a');
      final b = await newPaper('b');
      await db.aiJobsDao.enqueue(a);
      clock.advance(const Duration(seconds: 1));
      await db.aiJobsDao.enqueue(b);
      // Simulate the other isolate winning the race for `a`.
      await db.customStatement(
        "UPDATE ai_jobs SET status = 'processing' WHERE paper_id = ?",
        [a],
      );
      expect((await db.aiJobsDao.claimNext())!.paperId, b);
    });

    test('markWaitingQuota until a time; releaseDue resumes it then', () async {
      final id = await newPaper();
      await db.aiJobsDao.enqueue(id);
      final job = (await db.aiJobsDao.claimNext())!;
      final until = clock.now.add(const Duration(hours: 2));
      await db.aiJobsDao.markWaitingQuota(job.id, until: until);

      expect(await paperStatus(id), AiStatus.waitingQuota);
      expect(await db.aiJobsDao.nextWakeUp(), until);
      expect(await db.aiJobsDao.releaseDueWaitingQuota(), 0);

      clock.advance(const Duration(hours: 2));
      expect(await db.aiJobsDao.releaseDueWaitingQuota(), 1);
      final back = (await db.aiJobsDao.getForPaper(id))!;
      expect(back.status, AiStatus.pending);
      expect(back.attempts, 0);
    });

    test('parkAllPending parks every pending job until the 1st', () async {
      final ids = [await newPaper('a'), await newPaper('b')];
      for (final id in ids) {
        await db.aiJobsDao.enqueue(id);
      }
      final until = DateTime(2027, 1, 1);
      expect(await db.aiJobsDao.parkAllPending(until: until), 2);
      for (final id in ids) {
        expect(await paperStatus(id), AiStatus.waitingQuota);
        expect((await db.aiJobsDao.getForPaper(id))!.nextAttemptAt, until);
      }
      expect(await db.aiJobsDao.nextRunnable(), isNull);
    });

    test('defer returns the job without using an attempt', () async {
      final id = await newPaper();
      await db.aiJobsDao.enqueue(id);
      final job = (await db.aiJobsDao.claimNext())!;
      await db.aiJobsDao.defer(job.id, code: 'offline');
      final back = (await db.aiJobsDao.getForPaper(id))!;
      expect(back.status, AiStatus.pending);
      expect(back.attempts, 0);
      expect(back.lastErrorCode, 'offline');
      expect(await db.aiJobsDao.nextRunnable(), isNotNull);
    });

    test('cancel drops the job and marks the paper not AI-read', () async {
      final id = await newPaper();
      await db.aiJobsDao.enqueue(id);
      await db.aiJobsDao.cancel(id);
      expect(await db.aiJobsDao.getForPaper(id), isNull);
      expect(await paperStatus(id), AiStatus.none);
    });

    test('markDone records the model', () async {
      final id = await newPaper();
      await db.aiJobsDao.enqueue(id);
      final job = (await db.aiJobsDao.claimNext())!;
      await db.aiJobsDao.markDone(job.id, model: 'gemma-4');
      final done = (await db.aiJobsDao.getForPaper(id))!;
      expect(done.modelUsed, 'gemma-4');
      expect(done.attempts, 1);
    });
  });

  test('watchCount reports pending jobs', () async {
    await db.aiJobsDao.enqueue(await newPaper('a'));
    await db.aiJobsDao.enqueue(await newPaper('b'));
    expect(await db.aiJobsDao.watchCount(AiStatus.pending).first, 2);
  });
}
