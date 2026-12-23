import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/premium/premium_service.dart';
import 'package:kagoj/core/services/remote_config_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/features/premium/domen/controllers/premium_controller.dart';
import 'package:kagoj/features/premium/presentation/pages/premium_page.dart';
import 'package:kagoj/features/premium/presentation/widgets/premium_widgets.dart';
import 'package:kagoj/features/premium/presentation/widgets/quota_paywall_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'premium_fakes.dart';

void main() {
  late FakeStore store;
  late FakePremiumApi api;
  final opened = <Uri>[];
  final now = DateTime(2026, 12, 20, 10);

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
    store = FakeStore();
    api = FakePremiumApi(now: now);
    opened.clear();
  });

  tearDown(() {
    Get.reset();
    Get.locale = null;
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

  Future<PremiumService> pump(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    Locale locale = const Locale('bn'),
    bool android = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final s = (await tester.runAsync(() async {
      final s = Get.put<PremiumService>(
        PremiumService(
          store: store,
          api: api,
          onUpgraded: () async {},
          purchasesSupported: () => android,
          clock: () => now,
          restoreWait: const Duration(milliseconds: 20),
        ),
      );
      Get.put<PremiumController>(
        PremiumController(
          service: s,
          openUrl: (u) async {
            opened.add(u);
            return true;
          },
        ),
      );
      return s;
    }))!;
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            home: const PremiumPage(config: AiConfig()),
          ),
        ),
      ),
    );
    await drain(tester);
    return s;
  }

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await drain(tester);
  }

  testWidgets('free user (bn, 360dp): plans, yearly saving, buy', (
    tester,
  ) async {
    final s = await pump(tester);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('premium_benefits')), findsOneWidget);
    expect(
      find.textContaining('৳799.00 /বছর', findRichText: true),
      findsOneWidget,
    ); // Store price shown as the store formats it.
    expect(
      find.textContaining('৳99.00 /মাস', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('৩৩% সাশ্রয়'), findsOneWidget);
    expect(find.textContaining('৩০০'), findsWidgets); // Premium limits.
    await tester.scrollUntilVisible(
      find.byKey(const Key('premium_usage')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('AI রিডিং: ২০ / ২০'), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const Key('plan_${PremiumService.monthlyId}')),
    );
    await tester.tap(find.byKey(const Key('plan_${PremiumService.monthlyId}')));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('premium_subscribe')));
    await tester.tap(find.byKey(const Key('premium_subscribe')));
    // The button spins until the store answers: pump, don't settle.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    expect(store.bought, [PremiumService.monthlyId]);
    expect(
      find.text(AppTranslations.bnStrings['premium.verifying']!),
      findsOneWidget,
    );

    api.tokens['t'] = api.active(productId: PremiumService.monthlyId);
    await tester.runAsync(() async {
      store.emit([purchase('t', productId: PremiumService.monthlyId)]);
      await Future<void>.delayed(const Duration(milliseconds: 30));
    });
    await drain(tester);
    expect(s.isPremium.value, isTrue);
    expect(find.byKey(const Key('premium_active')), findsOneWidget);
    expect(find.byKey(const Key('premium_subscribe')), findsNothing);

    await tester.tap(find.byKey(const Key('premium_manage')));
    await drain(tester);
    expect(opened.single.queryParameters, {
      'package': 'com.xpresolab.kagoj',
      'sku': PremiumService.monthlyId,
    });
    await unmount(tester);
  });

  testWidgets('restore with nothing owned (en, 1024dp)', (tester) async {
    await pump(tester, size: const Size(1024, 768), locale: const Locale('en'));
    expect(tester.takeException(), isNull);
    expect(find.text('Save 33%'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('premium_restore')));
    await tester.tap(find.byKey(const Key('premium_restore')));
    await drain(tester);
    expect(
      find.text(AppTranslations.enStrings['premium.restore_none']!),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('store unavailable → retry', (tester) async {
    store.available = false;
    await pump(tester);
    expect(find.byKey(const Key('premium_unavailable')), findsOneWidget);
    store.available = true;
    await tester.tap(find.byKey(const Key('premium_retry')));
    await drain(tester);
    expect(
      find.byKey(const Key('plan_${PremiumService.yearlyId}')),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('iPhone: no buying yet', (tester) async {
    await pump(tester, android: false);
    expect(find.byKey(const Key('premium_ios_soon')), findsOneWidget);
    expect(find.byKey(const Key('premium_subscribe')), findsNothing);
    await unmount(tester);
  });

  testWidgets('banner and limit sheet render (bn numerals)', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var taps = 0;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, _) => GetMaterialApp(
          translations: AppTranslations(),
          locale: const Locale('bn'),
          home: Scaffold(
            body: Column(
              children: [
                UpgradeBanner(count: 3, onTap: () => taps++),
                const Expanded(child: QuotaPaywallSheet()),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.textContaining('৩টি কাগজ'), findsOneWidget);
    await tester.tap(find.byKey(const Key('upgrade_banner_go')));
    expect(taps, 1);
    expect(find.byKey(const Key('quota_sheet_upgrade')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('every premium key exists in bn and en', () {
    final bnKeys = AppTranslations.bnStrings.keys
        .where((k) => k.startsWith('premium.'))
        .toSet();
    final enKeys = AppTranslations.enStrings.keys
        .where((k) => k.startsWith('premium.'))
        .toSet();
    expect(bnKeys, enKeys);
    expect(bnKeys, isNotEmpty);
  });
}
