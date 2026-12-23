import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Value;
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/services/permission_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/reminders/domen/controllers/reminders_controller.dart';
import 'package:kagoj/features/reminders/presentation/pages/reminders_page.dart';
import 'package:kagoj/features/reminders/presentation/widgets/notification_permission_banner.dart';

import '../../database/test_db.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

class _FakePermissions extends PermissionService {
  _FakePermissions(this.status, {this.afterRequest});
  AppPermissionStatus status;
  final AppPermissionStatus? afterRequest;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<AppPermissionStatus> notificationStatus() async => status;

  @override
  Future<AppPermissionStatus> requestNotifications() async {
    requests++;
    return status = afterRequest ?? status;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

void main() {
  late TestClock clock;
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
  });

  tearDown(() async {
    Get.reset();
    Get.locale = null;
    await db.close();
  });

  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<RemindersController> pump(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    Locale locale = const Locale('bn'),
    PermissionService? permissions,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = (await tester.runAsync(
      () async => Get.put(
        RemindersController(database: () async => db, clock: () => clock.now),
      ),
    ))!;
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            home: RemindersPage(
              banner: NotificationPermissionBanner(
                permissions:
                    permissions ??
                    _FakePermissions(AppPermissionStatus.granted),
              ),
            ),
          ),
        ),
      ),
    );
    await drain(tester);
    return c;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await drain(tester);
  }

  Future<Reminder> add(String title, DateTime due, {String? paperId}) =>
      db.remindersDao.upsert(
        RemindersCompanion(
          paperId: Value(paperId),
          title: Value(title),
          dueAt: Value(due),
          remindAt: Value(due.subtract(const Duration(days: 1))),
        ),
      );

  testWidgets('empty: friendly message, no banner when granted', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byKey(const Key('reminders_page_empty')), findsOneWidget);
    expect(find.text(bn['reminder.upcoming_empty_title']!), findsOneWidget);
    expect(find.byKey(const Key('notif_banner')), findsNothing);
    await unmount(tester);
  });

  testWidgets('360dp Bangla: sections with paper names, no overflow', (
    tester,
  ) async {
    final paper = await db.papersDao.createPaper(
      samplePaper(title: 'DESCO bill', type: PaperType.bill),
    );
    await add('Pay DESCO', DateTime(2026, 12, 22, 9), paperId: paper);
    await add('Renew passport', DateTime(2027, 3, 1, 9));
    await add('Missed', DateTime(2026, 12, 18, 9));
    await add('Today one', DateTime(2026, 12, 20, 18));
    await pump(tester);
    expect(tester.takeException(), isNull);

    for (final s in ['overdue', 'today', 'week', 'later']) {
      expect(find.byKey(Key('section_$s')), findsOneWidget);
    }
    expect(find.text(bn['reminder.section_week']!), findsOneWidget);
    expect(find.textContaining('DESCO bill · শেষ তারিখ ২২'), findsOneWidget);
    // Order on screen follows the sections.
    final y = [
      'Missed',
      'Today one',
      'Pay DESCO',
      'Renew passport',
    ].map((t) => tester.getTopLeft(find.text(t)).dy).toList();
    expect(y, orderedEquals([...y]..sort()));
    await unmount(tester);
  });

  testWidgets('tick done hides it; Undo brings it back', (tester) async {
    final r = await add('Pay', DateTime(2026, 12, 22, 9));
    await pump(tester, locale: const Locale('en'));

    await tester.tap(find.byKey(Key('agenda_done_${r.id}')));
    await drain(tester);
    expect(find.byKey(Key('agenda_${r.id}')), findsNothing);
    expect((await db.remindersDao.getById(r.id))!.isDone, isTrue);
    expect(find.text(en['reminder.marked_done']!), findsOneWidget);

    await tester.tap(find.byKey(const Key('agenda_undo')));
    await drain(tester);
    expect((await db.remindersDao.getById(r.id))!.isDone, isFalse);
    expect(find.byKey(Key('agenda_${r.id}')), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('reminders of deleted papers are not listed', (tester) async {
    final paper = await db.papersDao.createPaper(samplePaper(title: 'Old'));
    await add('Gone', DateTime(2026, 12, 22, 9), paperId: paper);
    await db.papersDao.softDelete(paper);
    await pump(tester);
    expect(find.text('Gone'), findsNothing);
    await unmount(tester);
  });

  testWidgets('banner: denied → asks; permanently denied → settings', (
    tester,
  ) async {
    final asks = _FakePermissions(
      AppPermissionStatus.denied,
      afterRequest: AppPermissionStatus.granted,
    );
    await pump(tester, permissions: asks, locale: const Locale('en'));
    expect(find.text(en['reminder.notif_off']!), findsOneWidget);
    await tester.tap(find.byKey(const Key('notif_banner_on')));
    await tester.pumpAndSettle();
    expect(asks.requests, 1);
    expect(find.byKey(const Key('notif_banner')), findsNothing);
    await unmount(tester);
    Get.reset();

    final blocked = _FakePermissions(AppPermissionStatus.permanentlyDenied);
    await pump(tester, permissions: blocked, locale: const Locale('en'));
    expect(find.text(en['notification.open_settings']!), findsOneWidget);
    await tester.tap(find.byKey(const Key('notif_banner_on')));
    await tester.pumpAndSettle();
    expect(blocked.settingsOpened, 1);
    expect(blocked.requests, 0);
    await unmount(tester);
  });

  testWidgets('tablet (1024dp): width-capped, no overflow', (tester) async {
    final r = await add('Pay', DateTime(2026, 12, 22, 9));
    await pump(tester, size: const Size(1024, 800), locale: const Locale('en'));
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(Key('agenda_${r.id}'))).width,
      lessThanOrEqualTo(720),
    );
    await unmount(tester);
  });
}
