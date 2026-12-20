import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/localization/locale_controller.dart';
import 'package:kagoj/core/services/permission_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/features/onboarding/domen/controllers/onboarding_controller.dart';
import 'package:kagoj/features/onboarding/presentation/pages/onboarding_page.dart';
import 'package:kagoj/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePermissions extends PermissionService {
  FakePermissions(this.answer);
  AppPermissionStatus answer;
  int requests = 0;
  int settingsOpened = 0;

  @override
  Future<AppPermissionStatus> requestNotifications() async {
    requests++;
    return answer;
  }

  @override
  Future<bool> openSettings() async {
    settingsOpened++;
    return true;
  }
}

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

void main() {
  late List<String> routes;
  late FakePermissions perms;
  late UserPrefService prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = UserPrefService()..resetForTest();
    await prefs.init();
    routes = [];
    perms = FakePermissions(AppPermissionStatus.granted);
  });

  tearDown(() {
    Get.reset();
    Get.locale = null;
  });

  OnboardingController controller() => OnboardingController(
    permissions: perms,
    prefs: prefs,
    navigate: routes.add,
  );

  group('OnboardingController', () {
    test('privacy step is gated by the 18+ confirmation', () async {
      final c = controller();
      await c.next();
      await c.next();
      expect(c.step, OnboardingStep.privacy);

      await c.next();
      expect(c.step, OnboardingStep.privacy, reason: 'blocked');
      expect(c.showAgeError.value, isTrue);

      c.setAgeConfirmed(true);
      expect(c.showAgeError.value, isFalse);
      await c.next();
      expect(c.step, OnboardingStep.notifications);
      expect(c.isLast, isTrue);
    });

    test('swiping past privacy without confirmation bounces back', () {
      final c = controller();
      c.onPageChanged(OnboardingStep.notifications.index);
      expect(c.step, OnboardingStep.privacy);
      expect(c.showAgeError.value, isTrue);
    });

    test('back walks to the previous step and stops at the first', () async {
      final c = controller();
      await c.next();
      await c.back();
      await c.back();
      expect(c.currentIndex.value, 0);
    });

    test('Allow + granted → finishes onboarding and goes home', () async {
      final c = controller();
      await c.allowNotifications();
      expect(perms.requests, 1);
      expect(prefs.notificationRationaleShown, isTrue);
      expect(prefs.hasOnboarded, isTrue);
      expect(routes, [AppRoutes.home]);
    });

    test(
      'Allow + denied → stays to show the outcome; Get started finishes',
      () async {
        perms.answer = AppPermissionStatus.denied;
        final c = controller();
        await c.allowNotifications();
        expect(c.notificationStatus.value, AppPermissionStatus.denied);
        expect(prefs.hasOnboarded, isFalse);
        expect(routes, isEmpty);

        await c.finish();
        expect(prefs.hasOnboarded, isTrue);
        expect(routes, [AppRoutes.home]);
      },
    );

    test('permanently denied → can open settings', () async {
      perms.answer = AppPermissionStatus.permanentlyDenied;
      final c = controller();
      await c.allowNotifications();
      await c.openSettings();
      expect(perms.settingsOpened, 1);
    });

    test('Not now → finishes without asking the OS', () async {
      final c = controller();
      await c.skipNotifications();
      expect(perms.requests, 0);
      expect(prefs.notificationRationaleShown, isTrue);
      expect(prefs.hasOnboarded, isTrue);
      expect(routes, [AppRoutes.home]);
    });

    test('finish navigates only once on double tap', () async {
      final c = controller();
      await Future.wait([c.finish(), c.finish()]);
      expect(routes, [AppRoutes.home]);
    });
  });

  group('OnboardingPage', () {
    Future<void> pumpPage(WidgetTester tester, Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final locale = Get.put(
        LocaleController(
          initialLanguage: AppTranslations.bn,
          applyLocale: (l) async => Get.locale = l,
        ),
      );
      Get.put(controller());
      // Mirrors KagojApp: design size from the screen, app rebuilt on
      // language change.
      await tester.pumpWidget(
        Builder(
          builder: (context) => ScreenUtilInit(
            designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
            minTextAdapt: true,
            builder: (_, _) => Obx(
              () => GetMaterialApp(
                translations: AppTranslations(),
                locale: locale.locale,
                theme: AppTheme.light,
                home: const OnboardingPage(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> walkThrough(WidgetTester tester) async {
      // Step 1 in Bangla; switch to English live.
      expect(find.text(bn['onboarding.language_title']!), findsOneWidget);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();
      expect(find.text(en['onboarding.language_title']!), findsOneWidget);
      expect(prefs.appLanguage, 'en');

      final next = find.byKey(const Key('onboarding_next'));
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text(en['onboarding.intro_title']!), findsOneWidget);

      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text(en['privacy.title']!), findsOneWidget);
      expect(find.text(en['privacy.gemini']!), findsOneWidget);

      // Blocked until the age box is ticked.
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.text(en['privacy.age_required']!), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('age_checkbox')));
      await tester.tap(find.byKey(const Key('age_checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();

      // Last step: own buttons, no bottom bar.
      expect(find.text(en['notification.title']!), findsOneWidget);
      expect(next, findsNothing);
      await tester.tap(find.text(en['notification.not_now']!));
      await tester.pumpAndSettle();
      expect(routes, [AppRoutes.home]);
      expect(prefs.hasOnboarded, isTrue);
    }

    testWidgets('full flow on a small phone (360dp)', (tester) async {
      await pumpPage(tester, const Size(360, 740));
      await walkThrough(tester);
    });

    testWidgets('full flow on a tablet (1000dp, side-by-side)', (tester) async {
      await pumpPage(tester, const Size(1000, 760));
      await walkThrough(tester);
    });

    testWidgets('Bangla text fits a 360dp phone on every step', (tester) async {
      await pumpPage(tester, const Size(360, 640));
      final c = Get.find<OnboardingController>();
      c.setAgeConfirmed(true);
      for (var i = 0; i < OnboardingController.stepCount - 1; i++) {
        // Tap, don't `await c.next()`: the page animation only advances
        // while the test pumps frames, so awaiting it here would deadlock.
        await tester.tap(find.byKey(const Key('onboarding_next')));
        await tester.pumpAndSettle();
      }
      expect(find.text(bn['notification.title']!), findsOneWidget);
      // Any RenderFlex overflow would have failed the test already.
    });
  });
}
