import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Value;
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/features/reminders/data/reminder_scheduler.dart';
import 'package:kagoj/features/reminders/domen/services/reminder_notification_service.dart';

import '../../database/test_db.dart';
import 'fake_gateway.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TestClock clock;
  late AppDatabase db;
  late FakeGateway gateway;
  late StreamController<String> langs;
  late String lang;
  late List<String> routes;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    gateway = FakeGateway();
    langs = StreamController<String>.broadcast();
    lang = 'bn';
    routes = [];
  });

  tearDown(() async {
    Get.reset();
    await langs.close();
    await db.close();
  });

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 60));

  ReminderNotificationService make() => Get.put(
    ReminderNotificationService(
      db: db,
      gateway: gateway,
      language: () => lang,
      languageChanges: langs.stream,
      debounce: const Duration(milliseconds: 10),
      clock: () => clock.now,
      navigate: routes.add,
    ),
  );

  Future<Reminder> add(String? paperId) => db.remindersDao.upsert(
    RemindersCompanion(
      paperId: Value(paperId),
      title: const Value('Pay'),
      dueAt: Value(DateTime(2026, 12, 28, 9)),
      remindAt: Value(DateTime(2026, 12, 25, 9)),
    ),
  );

  test(
    'creates the channel in the app language and syncs on changes',
    () async {
      make();
      await settle();
      expect(gateway.channelName, 'রিমাইন্ডার');
      expect(gateway.scheduled, isEmpty);

      final r = await add(null);
      await settle();
      expect(gateway.scheduled.keys, [r.notificationId]);

      await db.remindersDao.markDone(r.id);
      await settle();
      expect(gateway.scheduled, isEmpty);
    },
  );

  test('language change renames the channel and rewrites the text', () async {
    final p = await db.papersDao.createPaper(samplePaper(title: 'Gas'));
    final r = await add(p);
    make();
    await settle();
    expect(gateway.scheduled[r.notificationId]!.body, startsWith('শেষ তারিখ'));

    lang = 'en';
    langs.add('en');
    await settle();
    expect(gateway.channelName, 'Reminders');
    expect(gateway.scheduled[r.notificationId]!.body, startsWith('Due'));
  });

  test('a launch tap waits for home, then opens the paper', () async {
    gateway.launch = const ReminderPayload(
      reminderId: 'r1',
      paperId: 'paper-1',
      signature: 's',
    ).encode();
    final s = make();
    await settle();
    expect(routes, isEmpty);
    s.markReady();
    expect(routes, ['/paper/paper-1']);
  });

  test('taps while running navigate at once; no paper → reminders', () async {
    final s = make()..markReady();
    await settle();
    gateway.tap(
      const ReminderPayload(
        reminderId: 'r1',
        paperId: 'p9',
        signature: 's',
      ).encode(),
    );
    gateway.tap(
      const ReminderPayload(
        reminderId: 'r2',
        paperId: null,
        signature: 's',
      ).encode(),
    );
    await settle();
    expect(routes, ['/paper/p9', '/reminders']);
    expect(s.initialized, isTrue);
  });

  test('overlapping sync requests run one extra pass, not many', () async {
    final s = make();
    await settle();
    await add(null);
    final runs = [s.syncNow(), s.syncNow(), s.syncNow()];
    await Future.wait(runs);
    expect(gateway.scheduled, hasLength(1));
  });
}
