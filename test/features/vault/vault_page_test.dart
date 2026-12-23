import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Value;
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/services/file_storage_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/paper_detail/domen/controllers/paper_detail_controller.dart';
import 'package:kagoj/features/paper_detail/presentation/pages/paper_detail_page.dart';
import 'package:kagoj/features/vault/domen/controllers/vault_controller.dart';
import 'package:kagoj/features/vault/presentation/pages/vault_page.dart';
import 'package:kagoj/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../database/test_db.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

void main() {
  late TestClock clock;
  late AppDatabase db;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    SharedPreferences.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
    FileStorageService().initForTest('/nonexistent-kagoj-test');
  });

  tearDown(() async {
    Get.reset();
    Get.locale = null;
    await db.close();
  });

  Future<List<String>> seed(int n) async {
    final ids = <String>[];
    for (var i = 0; i < n; i++) {
      clock.advance(const Duration(minutes: 1));
      ids.add(
        await db.papersDao.createPaper(
          samplePaper(
            title: 'paper $i',
            type: i.isEven ? PaperType.bill : PaperType.receipt,
          ),
        ),
      );
    }
    return ids;
  }

  /// Lets drift (real async) answer, then settles the frame.
  /// Lets drift (real async) answer — a few rounds, since a newly built
  /// screen subscribes only after a frame — then settles.
  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<VaultController> pump(
    WidgetTester tester, {
    required Size size,
    Locale locale = const Locale('bn'),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = Get.put(
      VaultController(database: () async => db, searchDebounce: Duration.zero),
    );
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            initialRoute: AppRoutes.home,
            getPages: [
              GetPage<dynamic>(
                name: AppRoutes.home,
                page: () => const VaultPage(),
              ),
              GetPage<dynamic>(
                name: AppRoutes.paper,
                page: () => const PaperDetailPage(),
              ),
            ],
          ),
        ),
      ),
    );
    await drain(tester);
    return c;
  }

  /// Unmounts so drift's stream-close timers run inside the test.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await drain(tester);
  }

  Finder card(String id) => find.byKey(Key('paper_$id'));

  /// The paper view finds its controller by tag; register one on the test DB.
  /// Inside runAsync so its drift subscriptions live in the real zone.
  Future<void> detailFor(WidgetTester tester, String id) =>
      tester.runAsync(() async {
        Get.put(
          PaperDetailController(paperId: id, database: () async => db),
          tag: id,
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });

  testWidgets('empty vault shows the welcome view without search or chips', (
    tester,
  ) async {
    await pump(tester, size: const Size(360, 740));
    expect(find.byKey(const Key('vault_empty')), findsOneWidget);
    expect(find.text(bn['vault.empty_title']!), findsOneWidget);
    expect(find.byKey(const Key('vault_search')), findsNothing);
    await unmount(tester);
  });

  testWidgets('360dp Bangla: 2-column grid, chips with Bangla counts', (
    tester,
  ) async {
    final ids = await seed(5);
    await pump(tester, size: const Size(360, 740));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('vault_grid')), findsOneWidget);
    expect(find.text('${bn['vault.filter_all']!} ৫'), findsOneWidget);
    expect(find.text('${bn['paper_type.bill']!} ৩'), findsOneWidget);
    expect(find.byKey(const Key('filter_nid')), findsNothing);

    // Newest first: ids[4], ids[3] on the first row, ids[2] below.
    final a = tester.getTopLeft(card(ids[4]));
    final b = tester.getTopLeft(card(ids[3]));
    final c = tester.getTopLeft(card(ids[2]));
    expect(a.dy, b.dy);
    expect(b.dx, greaterThan(a.dx));
    expect(c.dy, greaterThan(a.dy));
    expect(c.dx, a.dx);
    await unmount(tester);
  });

  testWidgets('tablet (1024dp): two panes, tapping selects into the right', (
    tester,
  ) async {
    final ids = await seed(4);
    await pump(tester, size: const Size(1024, 800), locale: const Locale('en'));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('vault_pick_paper')), findsOneWidget);
    // Two grid columns in the 420dp list pane.
    expect(
      tester.getTopLeft(card(ids[3])).dy,
      tester.getTopLeft(card(ids[2])).dy,
    );
    expect(
      tester.getTopLeft(card(ids[1])).dy,
      greaterThan(tester.getTopLeft(card(ids[3])).dy),
    );

    await detailFor(tester, ids[2]);
    await tester.tap(find.text('paper 2'));
    await drain(tester);
    expect(find.byKey(const Key('vault_pick_paper')), findsNothing);
    expect(find.byType(PaperDetailPage), findsNothing, reason: 'no new route');
    expect(find.text(en['paper.details']!), findsOneWidget);
    expect(find.text('paper 2'), findsNWidgets(2)); // Card + pane title.
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('tablet: deleting the selected paper empties the pane', (
    tester,
  ) async {
    final ids = await seed(2);
    await pump(tester, size: const Size(1024, 800), locale: const Locale('en'));
    await detailFor(tester, ids[1]);
    await tester.tap(find.text('paper 1'));
    await drain(tester);

    await tester.tap(find.byKey(const Key('paper_menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('paper_delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_ok')));
    await drain(tester);
    await tester.pump(const Duration(seconds: 3)); // Snackbar.
    await drain(tester);

    expect(find.byKey(const Key('vault_pick_paper')), findsOneWidget);
    expect(card(ids[1]), findsNothing);
    expect((await db.papersDao.getPaper(ids[1]))!.isDeleted, isTrue);
    await unmount(tester);
  });

  testWidgets('layout toggle switches to the list', (tester) async {
    await seed(2);
    final c = await pump(tester, size: const Size(360, 740));
    await tester.tap(find.byKey(const Key('vault_layout_toggle')));
    await drain(tester);
    expect(find.byKey(const Key('vault_list')), findsOneWidget);
    expect(find.byKey(const Key('vault_grid')), findsNothing);
    expect(tester.takeException(), isNull);
    expect(c.layout.value.name, 'list');
    await unmount(tester);
  });

  testWidgets('chip filters; no results offers "clear filters"', (
    tester,
  ) async {
    final ids = await seed(3); // 0, 2 bills; 1 receipt.
    await pump(tester, size: const Size(360, 740), locale: const Locale('en'));

    // Chips scroll sideways; the receipt chip starts off-screen.
    final receipt = find.byKey(
      const Key('filter_receipt'),
      skipOffstage: false,
    );
    await tester.ensureVisible(receipt);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('filter_receipt')));
    await drain(tester);
    expect(card(ids[1]), findsOneWidget);
    expect(card(ids[0]), findsNothing);

    await tester.enterText(find.byKey(const Key('vault_search')), 'zzz');
    await drain(tester);
    expect(find.byKey(const Key('vault_no_results')), findsOneWidget);
    expect(find.text(en['vault.no_results_title']!), findsOneWidget);

    await tester.tap(find.byKey(const Key('vault_clear_filters')));
    await drain(tester);
    for (final id in ids) {
      expect(card(id), findsOneWidget);
    }
    await unmount(tester);
  });

  testWidgets('search finds by field text', (tester) async {
    await seed(2);
    clock.advance(const Duration(minutes: 1));
    final id = await db.papersDao.createPaper(
      samplePaper(title: 'Fridge'),
      fields: [sampleField('model', 'Model', 'WFE-3X')],
    );
    await pump(tester, size: const Size(360, 740));
    await tester.enterText(find.byKey(const Key('vault_search')), 'wfe');
    await drain(tester);
    expect(card(id), findsOneWidget);
    expect(find.byKey(const Key('vault_grid')), findsOneWidget);
    expect(find.text('paper 0'), findsNothing);
    await unmount(tester);
  });

  testWidgets('star toggles favourite; tapping a card opens the paper', (
    tester,
  ) async {
    final ids = await seed(1);
    await pump(tester, size: const Size(360, 740));

    await tester.tap(find.byKey(Key('fav_${ids[0]}')));
    await drain(tester);
    expect((await db.papersDao.getPaper(ids[0]))!.isFavorite, isTrue);

    await detailFor(tester, ids[0]);
    await tester.tap(find.text('paper 0'));
    await drain(tester);
    expect(find.byType(PaperDetailPage), findsOneWidget);
    expect(find.text(bn['paper.details']!), findsOneWidget);
    await unmount(tester);
  });
}
