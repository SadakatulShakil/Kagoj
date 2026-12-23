import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/core/notifications/notification_gateway.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/reminders/data/reminder_scheduler.dart';
import 'package:kagoj/features/reminders/data/reminder_text.dart';

import '../../database/test_db.dart';
import 'fake_gateway.dart';

void main() {
  late TestClock clock;
  late AppDatabase db;
  late FakeGateway gateway;
  late String lang;
  late ReminderScheduler scheduler;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    gateway = FakeGateway();
    lang = 'bn';
    scheduler = ReminderScheduler(
      db: db,
      gateway: gateway,
      language: () => lang,
      clock: () => clock.now,
    );
  });
  tearDown(() => db.close());

  Future<String> paper(String title) =>
      db.papersDao.createPaper(samplePaper(title: title, type: PaperType.bill));

  Future<Reminder> reminder(
    String? paperId, {
    String title = 'Pay',
    required DateTime remindAt,
    DateTime? dueAt,
    ReminderRepeat repeat = ReminderRepeat.none,
  }) => db.remindersDao.upsert(
    RemindersCompanion(
      paperId: Value(paperId),
      title: Value(title),
      dueAt: Value(dueAt ?? remindAt.add(const Duration(days: 3))),
      remindAt: Value(remindAt),
      repeat: Value(repeat),
    ),
  );

  test('schedules future reminders with text and payload', () async {
    final p = await paper('DESCO bill');
    final r = await reminder(
      p,
      remindAt: DateTime(2026, 12, 25, 9),
      dueAt: DateTime(2026, 12, 28, 9),
    );

    final result = await scheduler.sync();
    expect(result.scheduled, 1);
    final n = gateway.scheduled[r.notificationId]!;
    expect(n.at, DateTime(2026, 12, 25, 9));
    expect(n.title, 'Pay');
    expect(n.body, 'শেষ তারিখ ২৮ ডিসেম্বর ২০২৬ · DESCO bill');
    expect(n.repeat, NotificationRepeat.none);
    final payload = ReminderPayload.decode(n.payload)!;
    expect(payload.reminderId, r.id);
    expect(payload.paperId, p);
  });

  test('second sync with no changes touches nothing', () async {
    await reminder(null, remindAt: DateTime(2026, 12, 25, 9));
    await scheduler.sync();
    final again = await scheduler.sync();
    expect(again, (scheduled: 0, cancelled: 0, unchanged: 1));
    expect(gateway.scheduleCalls, 1);
  });

  test('past one-offs are not scheduled', () async {
    await reminder(null, remindAt: DateTime(2026, 12, 19, 9));
    expect((await scheduler.sync()).scheduled, 0);
    expect(gateway.scheduled, isEmpty);
  });

  test('a changed reminder is rescheduled (cancel + schedule)', () async {
    final r = await reminder(null, remindAt: DateTime(2026, 12, 25, 9));
    await scheduler.sync();
    await db.remindersDao.upsert(
      RemindersCompanion(
        id: Value(r.id),
        remindAt: Value(DateTime(2026, 12, 26, 18)),
      ),
    );
    final result = await scheduler.sync();
    expect(result.scheduled, 1);
    expect(gateway.cancelledIds, [r.notificationId]);
    expect(gateway.scheduled[r.notificationId]!.at, DateTime(2026, 12, 26, 18));
  });

  test('done, deleted, and deleted-paper reminders are cancelled', () async {
    final p = await paper('Gas bill');
    final a = await reminder(null, remindAt: DateTime(2026, 12, 25, 9));
    final b = await reminder(null, remindAt: DateTime(2026, 12, 26, 9));
    final c = await reminder(p, remindAt: DateTime(2026, 12, 27, 9));
    final keep = await reminder(null, remindAt: DateTime(2026, 12, 28, 9));
    await scheduler.sync();
    expect(gateway.scheduled, hasLength(4));

    await db.remindersDao.markDone(a.id);
    await db.remindersDao.softDelete(b.id);
    await db.papersDao.softDelete(p);
    final result = await scheduler.sync();
    expect(result.cancelled, 3);
    expect(gateway.scheduled.keys, [keep.notificationId]);
    expect(c.notificationId, isNot(keep.notificationId));
  });

  test('a paper rename and a language change refresh the text', () async {
    final p = await paper('Gas');
    final r = await reminder(p, remindAt: DateTime(2026, 12, 25, 9));
    await scheduler.sync();

    await db.papersDao.updatePaper(
      p,
      const PapersCompanion(title: Value('Titas gas')),
    );
    await scheduler.sync();
    expect(gateway.scheduled[r.notificationId]!.body, endsWith('Titas gas'));

    lang = 'en';
    expect((await scheduler.sync()).scheduled, 1);
    expect(
      gateway.scheduled[r.notificationId]!.body,
      'Due 28 December 2026 · Titas gas',
    );
  });

  test(
    'only the soonest ${ReminderScheduler.maxPending} are pending',
    () async {
      final all = <Reminder>[];
      for (var i = 0; i < ReminderScheduler.maxPending + 5; i++) {
        all.add(
          await reminder(
            null,
            title: 'r$i',
            remindAt: DateTime(2027, 1, 1, 9).add(Duration(days: i)),
          ),
        );
      }
      await scheduler.sync();
      expect(gateway.scheduled, hasLength(ReminderScheduler.maxPending));
      expect(gateway.scheduled.containsKey(all.last.notificationId), isFalse);

      // As earlier ones are done, later ones move into the window.
      await db.remindersDao.markDone(all.first.id);
      await scheduler.sync();
      expect(gateway.scheduled.containsKey(all.first.notificationId), isFalse);
      expect(
        gateway.scheduled.containsKey(
          all[ReminderScheduler.maxPending].notificationId,
        ),
        isTrue,
      );
    },
  );

  test('repeating reminders: OS repeat, next occurrence, stable', () async {
    final m = await reminder(
      null,
      title: 'Rent',
      remindAt: DateTime(2026, 10, 5, 9), // Past: next is 5 Jan.
      repeat: ReminderRepeat.monthly,
    );
    await scheduler.sync();
    final n = gateway.scheduled[m.notificationId]!;
    expect(n.repeat, NotificationRepeat.monthly);
    expect(n.at, DateTime(2027, 1, 5, 9));
    expect(n.body, 'প্রতি মাসে');

    clock.now = DateTime(2027, 1, 6); // After it fired: same signature.
    expect((await scheduler.sync()).scheduled, 0);
  });

  group('nextFire', () {
    final now = DateTime(2026, 12, 20, 10);

    test('one-off: itself if future, else null', () {
      expect(
        ReminderScheduler.nextFire(
          DateTime(2026, 12, 21),
          ReminderRepeat.none,
          now,
        ),
        DateTime(2026, 12, 21),
      );
      expect(
        ReminderScheduler.nextFire(
          DateTime(2026, 12, 20, 9),
          ReminderRepeat.none,
          now,
        ),
        isNull,
      );
    });

    test('monthly: later today, next month, skips months without the day', () {
      expect(
        ReminderScheduler.nextFire(
          DateTime(2026, 6, 20, 18),
          ReminderRepeat.monthly,
          now,
        ),
        DateTime(2026, 12, 20, 18),
      );
      expect(
        ReminderScheduler.nextFire(
          DateTime(2026, 6, 20, 9),
          ReminderRepeat.monthly,
          now,
        ),
        DateTime(2027, 1, 20, 9),
      );
      // The 31st: December has one but it's past; January next.
      expect(
        ReminderScheduler.nextFire(
          DateTime(2026, 1, 31, 9),
          ReminderRepeat.monthly,
          DateTime(2027, 1, 31, 10),
        ),
        DateTime(2027, 3, 31, 9),
        reason: 'February has no 31st',
      );
    });

    test('yearly: same date next year; 29 Feb only in leap years', () {
      expect(
        ReminderScheduler.nextFire(
          DateTime(2020, 3, 1, 9),
          ReminderRepeat.yearly,
          now,
        ),
        DateTime(2027, 3, 1, 9),
      );
      expect(
        ReminderScheduler.nextFire(
          DateTime(2024, 2, 29, 9),
          ReminderRepeat.yearly,
          now,
        ),
        DateTime(2028, 2, 29, 9),
      );
    });
  });

  test('payload decode rejects junk', () {
    expect(ReminderPayload.decode(null), isNull);
    expect(ReminderPayload.decode('not json'), isNull);
    expect(ReminderPayload.decode('{"x":1}'), isNull);
    const p = ReminderPayload(reminderId: 'r', paperId: null, signature: 's');
    expect(ReminderPayload.decode(p.encode())!.paperId, isNull);
  });

  test(
    'ReminderText: empty title falls back to the paper, then a default',
    () async {
      const text = ReminderText('en');
      final id = await db.papersDao.createPaper(
        samplePaper(title: '', type: PaperType.warranty),
      );
      final paperRow = (await db.papersDao.getPaper(id))!;
      final r = await reminder(id, title: ' ', remindAt: DateTime(2027, 1, 1));
      expect(text.title(r, paperRow), 'Warranty');
      expect(text.body(r, paperRow), 'Due 4 January 2027');
      expect(text.title(r, null), 'Paper reminder');
    },
  );
}
