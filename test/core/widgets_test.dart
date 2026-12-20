import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/network/network_controller.dart';
import 'package:kagoj/core/responsive/breakpoints.dart';
import 'package:kagoj/core/responsive/responsive_layout.dart';
import 'package:kagoj/core/services/update_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/core/widgets/async_state_builder.dart';
import 'package:kagoj/core/widgets/state_views.dart';
import 'package:kagoj/core/widgets/view_state.dart';

/// Minimal app shell mirroring KagojApp (screenutil + GetX translations).
Widget harness(Widget child, {String lang = 'bn'}) => ScreenUtilInit(
  designSize: const Size(360, 800),
  minTextAdapt: true,
  builder: (_, _) => GetMaterialApp(
    translations: AppTranslations(),
    locale: Locale(lang),
    theme: AppTheme.light,
    home: Scaffold(body: child),
  ),
);

Future<void> setSurface(WidgetTester tester, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  tearDown(Get.reset);

  group('Breakpoints', () {
    test('size classes', () {
      expect(Breakpoints.of(360), WindowSize.compact);
      expect(Breakpoints.of(599), WindowSize.compact);
      expect(Breakpoints.of(600), WindowSize.medium);
      expect(Breakpoints.of(840), WindowSize.expanded);
    });
  });

  group('ResponsiveLayout / TwoPane', () {
    Widget layout() => ResponsiveLayout(
      compact: (_) => const Text('compact'),
      expanded: (_) => const Text('expanded'),
    );

    testWidgets('small phone (360dp) → compact, single pane', (tester) async {
      await setSurface(tester, const Size(360, 780));
      await tester.pumpWidget(
        harness(
          Column(
            children: [
              layout(),
              const Expanded(
                child: TwoPane(
                  primary: Text('list'),
                  secondary: Text('detail'),
                ),
              ),
            ],
          ),
        ),
      );
      expect(find.text('compact'), findsOneWidget);
      expect(find.text('list'), findsOneWidget);
      expect(find.text('detail'), findsNothing);
    });

    testWidgets('tablet (1000dp) → expanded, two panes', (tester) async {
      await setSurface(tester, const Size(1000, 800));
      await tester.pumpWidget(
        harness(
          Column(
            children: [
              layout(),
              const Expanded(
                child: TwoPane(
                  primary: Text('list'),
                  secondary: Text('detail'),
                ),
              ),
            ],
          ),
        ),
      );
      expect(find.text('expanded'), findsOneWidget);
      expect(find.text('list'), findsOneWidget);
      expect(find.text('detail'), findsOneWidget);
    });

    testWidgets('medium falls back to compact when not provided', (
      tester,
    ) async {
      await setSurface(tester, const Size(700, 900));
      await tester.pumpWidget(harness(layout()));
      expect(find.text('compact'), findsOneWidget);
    });

    testWidgets('MaxWidthBox caps content width on tablets', (tester) async {
      await setSurface(tester, const Size(1200, 800));
      await tester.pumpWidget(
        harness(
          const MaxWidthBox(
            child: SizedBox(key: Key('c'), width: double.infinity, height: 10),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(const Key('c'))).width,
        Breakpoints.maxContentWidth,
      );
    });
  });

  group('state views', () {
    testWidgets('AsyncStateBuilder renders each state (bn)', (tester) async {
      await setSurface(tester, const Size(360, 780));
      var retried = 0;
      Future<void> show(ViewState<List<String>> s) async {
        await tester.pumpWidget(
          harness(
            AsyncStateBuilder<List<String>>(
              state: s,
              onRetry: () => retried++,
              builder: (_, v) => Text('data:${v.length}'),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));
      }

      await show(const ViewState.loading());
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await show(ViewState.fromValue(<String>[]));
      expect(
        find.text(AppTranslations.bnStrings['state.empty_title']!),
        findsOneWidget,
      );

      await show(ViewState.fromValue(['a', 'b']));
      expect(find.text('data:2'), findsOneWidget);

      await show(const ViewState.error(NetworkException()));
      expect(
        find.text(AppTranslations.bnStrings['error.network']!),
        findsOneWidget,
      );
      await tester.tap(find.text(AppTranslations.bnStrings['common.retry']!));
      expect(retried, 1);

      await show(const ViewState.offline());
      expect(
        find.text(AppTranslations.bnStrings['state.offline_title']!),
        findsOneWidget,
      );
    });

    testWidgets('views switch language (en)', (tester) async {
      await setSurface(tester, const Size(360, 780));
      await tester.pumpWidget(harness(const EmptyView(), lang: 'en'));
      expect(find.text('Nothing here yet'), findsOneWidget);
    });

    testWidgets('OfflineBanner follows NetworkController', (tester) async {
      await setSurface(tester, const Size(360, 780));
      final net = Get.put(NetworkController(connectivity: _FakeConnectivity()));
      await tester.pumpWidget(harness(const OfflineBanner()));
      await tester.pump(const Duration(milliseconds: 300));
      final bannerText = AppTranslations.bnStrings['state.offline_banner']!;
      expect(find.text(bannerText), findsNothing);

      net.applyForTest([ConnectivityResult.none]);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(bannerText), findsOneWidget);

      net.applyForTest([ConnectivityResult.wifi]);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(bannerText), findsNothing);
    });
  });

  group('NetworkController', () {
    test('offline detection and reconnect events', () async {
      final net = NetworkController(connectivity: _FakeConnectivity());
      final reconnects = <void>[];
      final sub = net.onReconnect.listen(reconnects.add);

      net.applyForTest([ConnectivityResult.none]);
      expect(net.isOffline, isTrue);
      net.applyForTest([]);
      expect(net.isOffline, isTrue, reason: 'empty list = no interface');
      net.applyForTest([ConnectivityResult.mobile]);
      expect(net.isOffline, isFalse);
      net.applyForTest([ConnectivityResult.wifi]);

      await Future<void>.delayed(Duration.zero);
      expect(reconnects, hasLength(1), reason: 'only offline → online fires');
      await sub.cancel();
    });
  });

  group('KagojApp.designSizeFor', () {
    test('phones scale to the 360×800 frame', () {
      expect(
        KagojApp.designSizeFor(const Size(360, 800)),
        const Size(360, 800),
      );
      expect(
        KagojApp.designSizeFor(const Size(412, 915)),
        const Size(360, 800),
      );
    });

    test('tablets are capped at 1.3× instead of ballooning', () {
      final d = KagojApp.designSizeFor(const Size(1000, 800));
      expect(1000 / d.width, closeTo(KagojApp.maxScale, 1e-9));
      expect(800 / d.height, closeTo(1.0, 1e-9));
    });

    test('empty screen falls back to the default', () {
      expect(KagojApp.designSizeFor(Size.zero), KagojApp.designSize);
    });
  });

  group('UpdateService.isNewer', () {
    test('semantic compare', () {
      expect(UpdateService.isNewer('1.2.0', '1.1.9'), isTrue);
      expect(UpdateService.isNewer('1.10', '1.9.9'), isTrue);
      expect(UpdateService.isNewer('1.0.0', '1.0.0'), isFalse);
      expect(UpdateService.isNewer('1.0', '1.0.1'), isFalse);
    });
  });
}

class _FakeConnectivity implements Connectivity {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => [
    ConnectivityResult.wifi,
  ];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      const Stream.empty();
}
