import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/daos/quota_dao.dart';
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

  group('QuotaDao', () {
    test('monthKey is zero-padded yyyy-MM', () {
      expect(QuotaDao.monthKey(DateTime(2026, 3, 9)), '2026-03');
      expect(QuotaDao.monthKey(DateTime(2026, 12, 31)), '2026-12');
    });

    test('a paper is counted once per month, even on retry', () async {
      expect(await db.quotaDao.consume('p1'), isTrue);
      expect(await db.quotaDao.consume('p1'), isFalse);
      expect(await db.quotaDao.consume('p2'), isTrue);
      expect(await db.quotaDao.usedThisMonth(), 2);
    });

    test(
      'counter resets with the month; same paper counts again next month',
      () async {
        await db.quotaDao.consume('p1');
        clock.now = DateTime(2027, 1, 1, 0, 5);
        expect(await db.quotaDao.usedThisMonth(), 0);
        expect(await db.quotaDao.consume('p1'), isTrue);
        expect(await db.quotaDao.usedInMonth('2026-12'), 1);
      },
    );

    test('hasRemaining respects the limit', () async {
      for (var i = 0; i < 20; i++) {
        await db.quotaDao.consume('p$i');
      }
      expect(await db.quotaDao.hasRemaining(20), isFalse);
      expect(await db.quotaDao.hasRemaining(21), isTrue);
    });

    test('deleting a paper does not refund quota', () async {
      final id = await db.papersDao.createPaper(samplePaper());
      await db.quotaDao.consume(id);
      await (db.delete(db.papers)..where((p) => p.id.equals(id))).go();
      expect(await db.quotaDao.usedThisMonth(), 1);
    });
  });

  group('RemindersDao', () {
    RemindersCompanion reminder(
      String title,
      Duration inFuture, {
      String? paperId,
    }) => RemindersCompanion(
      paperId: Value(paperId),
      title: Value(title),
      dueAt: Value(clock.now.add(inFuture + const Duration(days: 2))),
      remindAt: Value(clock.now.add(inFuture)),
    );

    test('upsert allocates unique notification ids and timestamps', () async {
      final a = await db.remindersDao.upsert(
        reminder('a', const Duration(days: 1)),
      );
      final b = await db.remindersDao.upsert(
        reminder('b', const Duration(days: 2)),
      );
      expect(a.notificationId, 1);
      expect(b.notificationId, 2);
      expect(a.createdAt, clock.now);
      expect(a.source, ReminderSource.user);
      expect(a.repeat, ReminderRepeat.none);
    });

    test(
      'upsert with an existing id updates and keeps notification id',
      () async {
        final a = await db.remindersDao.upsert(
          reminder('a', const Duration(days: 1)),
        );
        clock.advance(const Duration(hours: 1));
        final updated = await db.remindersDao.upsert(
          a.toCompanion(false).copyWith(title: const Value('a2')),
        );
        expect(updated.id, a.id);
        expect(updated.title, 'a2');
        expect(updated.notificationId, a.notificationId);
        expect(updated.createdAt, a.createdAt);
        expect(updated.updatedAt, clock.now);
      },
    );

    test(
      'watchUpcoming: future, not done, not deleted, soonest first',
      () async {
        final later = await db.remindersDao.upsert(
          reminder('later', const Duration(days: 5)),
        );
        final soon = await db.remindersDao.upsert(
          reminder('soon', const Duration(days: 1)),
        );
        final done = await db.remindersDao.upsert(
          reminder('done', const Duration(days: 2)),
        );
        final gone = await db.remindersDao.upsert(
          reminder('gone', const Duration(days: 3)),
        );
        await db.remindersDao.upsert(
          reminder('past', const Duration(days: -1)),
        );
        await db.remindersDao.markDone(done.id);
        await db.remindersDao.softDelete(gone.id);

        final upcoming = await db.remindersDao.watchUpcoming().first;
        expect(upcoming.map((r) => r.id), [soon.id, later.id]);
      },
    );

    test('allActive includes overdue ones (reschedule after reboot)', () async {
      await db.remindersDao.upsert(reminder('past', const Duration(days: -1)));
      await db.remindersDao.upsert(reminder('future', const Duration(days: 1)));
      expect((await db.remindersDao.allActive()).map((r) => r.title), [
        'past',
        'future',
      ]);
    });

    test('watchForPaper scopes to one paper', () async {
      final p = await db.papersDao.createPaper(samplePaper());
      await db.remindersDao.upsert(
        reminder('mine', const Duration(days: 1), paperId: p),
      );
      await db.remindersDao.upsert(reminder('other', const Duration(days: 1)));
      final mine = await db.remindersDao.watchForPaper(p).first;
      expect(mine.map((r) => r.title), ['mine']);
    });
  });

  group('replaceAiReminders', () {
    test(
      'skips past dates, notifies 3 days before at 09:00, replaces on re-read',
      () async {
        final id = await db.papersDao.createPaper(samplePaper());
        final userReminder = await db.remindersDao.upsert(
          RemindersCompanion(
            paperId: Value(id),
            title: const Value('mine'),
            dueAt: Value(DateTime(2027, 1, 5)),
            remindAt: Value(DateTime(2027, 1, 5)),
          ),
        );

        final first = await db.remindersDao.replaceAiReminders(id, [
          (
            title: 'Pay bill',
            dueDate: DateTime(2026, 12, 28),
            repeat: ReminderRepeat.monthly,
          ),
          (
            title: 'Old',
            dueDate: DateTime(2026, 11, 1),
            repeat: ReminderRepeat.none,
          ),
          (
            title: 'Tomorrow',
            dueDate: DateTime(2026, 12, 21),
            repeat: ReminderRepeat.none,
          ),
        ]);
        expect(first.map((r) => r.title), ['Pay bill', 'Tomorrow']);
        expect(first[0].dueAt, DateTime(2026, 12, 28, 9));
        expect(first[0].remindAt, DateTime(2026, 12, 25, 9));
        expect(first[0].source, ReminderSource.ai);
        expect(first[0].repeat, ReminderRepeat.monthly);
        // Lead time would be in the past: at least an hour from now.
        expect(first[1].remindAt, DateTime(2026, 12, 20, 11));

        await db.remindersDao.replaceAiReminders(id, [
          (
            title: 'Pay bill',
            dueDate: DateTime(2026, 12, 28),
            repeat: ReminderRepeat.monthly,
          ),
        ]);
        final active = await db.remindersDao.allActive();
        expect(active.map((r) => r.title).toList()..sort(), [
          'Pay bill',
          'mine',
        ]);
        expect(
          (await db.remindersDao.getById(userReminder.id))!.isDeleted,
          isFalse,
        );
      },
    );
  });
}
