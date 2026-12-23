import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/localization/locale_controller.dart';
import 'package:kagoj/core/security/app_lock_service.dart';
import 'package:kagoj/core/services/permission_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/core/theme/theme_controller.dart';
import 'package:kagoj/features/settings/data/data_wipe_service.dart';
import 'package:kagoj/features/settings/data/export_service.dart';
import 'package:kagoj/features/settings/domen/controllers/app_lock_setup_controller.dart';
import 'package:kagoj/features/settings/domen/controllers/settings_controller.dart';
import 'package:kagoj/features/settings/presentation/pages/app_lock_setup_page.dart';
import 'package:kagoj/features/settings/presentation/pages/lock_screen.dart';
import 'package:kagoj/features/settings/presentation/pages/privacy_policy_page.dart';
import 'package:kagoj/features/settings/presentation/pages/settings_page.dart';
import 'package:kagoj/routes/app_routes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/security/fake_biometrics.dart';

class _Perms extends PermissionService {
  _Perms(this.status);
  AppPermissionStatus status;
  int opened = 0;

  @override
  Future<AppPermissionStatus> notificationStatus() async => status;

  @override
  Future<bool> openSettings() async {
    opened++;
    return true;
  }
}

class _FakeExporter implements ExportService {
  bool fail = false;
  @override
  Future<ExportResult> export({
    String lang = 'bn',
    void Function(int done, int total)? onProgress,
  }) async {
    if (fail) throw StateError('disk full');
    onProgress?.call(2, 2);
    return ExportResult(
      file: File('x.zip'),
      papers: 2,
      files: 3,
      missingFiles: 0,
    );
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _FakeWiper implements DataWipeService {
  int wipes = 0;
  bool fail = false;
  @override
  Future<void> wipeAll() async {
    wipes++;
    if (fail) throw StateError('nope');
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late FakeBiometrics bio;
  late _Perms perms;
  late _FakeExporter exporter;
  late _FakeWiper wiper;
  late List<String> shared;
  late int wipedNav;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
    bio = FakeBiometrics();
    perms = _Perms(AppPermissionStatus.granted);
    exporter = _FakeExporter();
    wiper = _FakeWiper();
    shared = [];
    wipedNav = 0;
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

  AppLockService lockService() => Get.put<AppLockService>(
    AppLockService(
      biometrics: bio,
      secureWindow: FakeSecureWindow(),
      hashRounds: 10,
    ),
  );

  Future<SettingsController> pumpSettings(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    String lang = 'bn',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = (await tester.runAsync(() async {
      final locale = Get.put<LocaleController>(
        LocaleController(initialLanguage: lang, applyLocale: (_) async {}),
      );
      final theme = Get.put<ThemeController>(
        ThemeController(initialMode: ThemeMode.system),
      );
      final lock = lockService();
      return Get.put<SettingsController>(
        SettingsController(
          locale: locale,
          theme: theme,
          lock: lock,
          permissions: perms,
          exporter: () async => exporter,
          wiper: () async => wiper,
          share: (f) async => shared.add(f.path),
          version: () async => '1.0.0 (7)',
          privacyUrl: () => '',
          afterWipe: () => wipedNav++,
        ),
      );
    }))!;
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: Locale(lang),
            theme: AppTheme.light,
            home: const SettingsPage(),
          ),
        ),
      ),
    );
    await drain(tester);
    return c;
  }

  Future<void> scrollTo(WidgetTester tester, Key key) async {
    await tester.scrollUntilVisible(
      find.byKey(key),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
  }

  testWidgets('bn 360dp: sections, Bangla version, no overflow', (
    tester,
  ) async {
    await pumpSettings(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('সেটিংস'), findsOneWidget);
    expect(find.text('বাংলা'), findsOneWidget);
    expect(find.text('ফোনের মতো'), findsOneWidget);
    expect(find.byKey(const Key('settings_change_pin')), findsNothing);
    await scrollTo(tester, const Key('settings_version'));
    expect(find.text('১.০.০ (৭)'), findsOneWidget);
  });

  testWidgets('en 1024dp renders', (tester) async {
    await pumpSettings(tester, size: const Size(1024, 768), lang: 'en');
    expect(tester.takeException(), isNull);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('App lock'), findsOneWidget);
  });

  testWidgets('lock switch opens PIN setup via the real route and turns on', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = (await tester.runAsync(() async {
      final lock = lockService();
      await Future<void>.delayed(Duration.zero);
      return Get.put<SettingsController>(
        SettingsController(
          locale: Get.put<LocaleController>(
            LocaleController(initialLanguage: 'bn', applyLocale: (_) async {}),
          ),
          theme: Get.put<ThemeController>(ThemeController()),
          lock: lock,
          permissions: perms,
          version: () async => '1.0.0',
          privacyUrl: () => '',
        ),
      );
    }))!;
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, _) => GetMaterialApp(
          translations: AppTranslations(),
          locale: const Locale('bn'),
          initialRoute: AppRoutes.settings,
          // Same shape as AppPages: GetPage<dynamic>.
          getPages: [
            GetPage<dynamic>(
              name: AppRoutes.settings,
              page: () => const SettingsPage(),
            ),
            GetPage<dynamic>(
              name: AppRoutes.lockSetup,
              page: () => const AppLockSetupPage(),
              binding: BindingsBuilder(() {
                Get.put<AppLockSetupController>(
                  AppLockSetupController(lock: c.lock),
                );
              }),
            ),
          ],
        ),
      ),
    );
    await drain(tester);
    await tester.tap(find.byKey(const Key('settings_lock')));
    await drain(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(AppLockSetupPage), findsOneWidget);
    for (final pin in ['246813', '246813']) {
      for (final d in pin.split('')) {
        await tester.tap(find.byKey(Key('pin_key_$d')));
        await tester.pump();
      }
      await drain(tester);
    }
    expect(find.byType(AppLockSetupPage), findsNothing);
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(c.lock.enabled.value, isTrue);
    expect(find.byKey(const Key('settings_change_pin')), findsOneWidget);
  });

  testWidgets('theme choice dialog changes the theme', (tester) async {
    final c = await pumpSettings(tester);
    await tester.tap(find.byKey(const Key('settings_theme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('choice_ThemeMode.dark')));
    await tester.pumpAndSettle();
    expect(c.theme.themeMode.value, ThemeMode.dark);
    expect(find.text('ডার্ক'), findsOneWidget);
  });

  testWidgets('lock on: PIN options appear; off removes them', (tester) async {
    final c = await pumpSettings(tester);
    await tester.runAsync(() => c.lock.setPin('2580'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings_change_pin')), findsOneWidget);
    expect(find.byKey(const Key('settings_biometric')), findsOneWidget);
    expect(find.byKey(const Key('settings_lock_delay')), findsOneWidget);
    expect(find.text('৩০ সেকেন্ড পর'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings_lock')));
    await drain(tester);
    expect(c.lock.enabled.value, isFalse);
    expect(find.byKey(const Key('settings_change_pin')), findsNothing);
  });

  testWidgets('notifications off → tap opens system settings', (tester) async {
    perms.status = AppPermissionStatus.denied;
    await pumpSettings(tester);
    await scrollTo(tester, const Key('settings_notifications'));
    expect(
      find.text(AppTranslations.bnStrings['settings.notif_off']!),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('settings_notifications')));
    expect(perms.opened, 1);
  });

  testWidgets('export: warning, progress, share', (tester) async {
    final c = await pumpSettings(tester);
    await scrollTo(tester, const Key('settings_export'));
    await tester.tap(find.byKey(const Key('settings_export')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('export_warning')), findsOneWidget);
    await tester.tap(find.byKey(const Key('export_go')));
    await drain(tester);
    expect(shared, ['x.zip']);
    expect(c.exportState.value, ExportState.done);
    expect(find.text('২টি কাগজ, ৩টি ফাইল তৈরি হয়েছে'), findsOneWidget);

    exporter.fail = true;
    await tester.tap(find.byKey(const Key('export_go')));
    await drain(tester);
    expect(find.byKey(const Key('export_error')), findsOneWidget);
  });

  testWidgets('delete all needs the typed word', (tester) async {
    await pumpSettings(tester);
    await scrollTo(tester, const Key('settings_delete'));
    await tester.tap(find.byKey(const Key('settings_delete')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete_kept')), findsOneWidget);
    FilledButton go() =>
        tester.widget<FilledButton>(find.byKey(const Key('delete_go')));
    expect(go().onPressed, isNull);
    await tester.enterText(find.byKey(const Key('delete_word')), 'মুছ');
    await tester.pump();
    expect(go().onPressed, isNull);

    wiper.fail = true;
    await tester.enterText(find.byKey(const Key('delete_word')), 'মুছুন');
    await tester.pump();
    await tester.tap(find.byKey(const Key('delete_go')));
    await drain(tester);
    expect(find.byKey(const Key('delete_error')), findsOneWidget);
    expect(wipedNav, 0);

    wiper.fail = false;
    await tester.enterText(find.byKey(const Key('delete_word')), ' DELETE ');
    await tester.pump();
    await tester.tap(find.byKey(const Key('delete_go')));
    await drain(tester);
    expect(wiper.wipes, 2);
    expect(wipedNav, 1);
  });

  group('lock screen', () {
    Future<AppLockService> pumpLocked(
      WidgetTester tester, {
      bool biometric = false,
    }) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final lock = (await tester.runAsync(() async {
        final s = lockService();
        await Future<void>.delayed(Duration.zero);
        await s.setPin('2580', biometric: biometric);
        s.locked.value = true;
        return s;
      }))!;
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(360, 640),
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: const Locale('bn'),
            builder: (context, child) => LockGate(child: child!),
            home: const Scaffold(body: Text('secret paper')),
          ),
        ),
      );
      await drain(tester);
      return lock;
    }

    Future<void> type(WidgetTester tester, String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.byKey(Key('pin_key_$d')));
        await tester.pump();
      }
      await drain(tester);
    }

    testWidgets('covers the app; right PIN opens it', (tester) async {
      final lock = await pumpLocked(tester);
      expect(find.byKey(const Key('lock_screen')), findsOneWidget);
      expect(find.text('৫'), findsOneWidget, reason: 'Bangla digits');
      expect(tester.takeException(), isNull);

      await type(tester, '1111');
      expect(find.text('ভুল পিন'), findsOneWidget);
      expect(lock.locked.value, isTrue);

      await type(tester, '2580');
      expect(lock.locked.value, isFalse);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('lock_screen')), findsNothing);
      expect(find.text('secret paper'), findsOneWidget);
    });

    testWidgets('fingerprint prompt on show; 5 misses → wait', (tester) async {
      bio.succeed = false;
      final lock = await pumpLocked(tester, biometric: true);
      expect(bio.prompts, 1);
      expect(find.byKey(const Key('lock_biometric')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'no Overlay needed');
      for (var i = 0; i < 5; i++) {
        await type(tester, '0000');
      }
      expect(find.byKey(const Key('lock_message')), findsOneWidget);
      expect(find.textContaining('সেকেন্ড পর'), findsOneWidget);
      expect(lock.waitSeconds, greaterThan(0));

      bio.succeed = true;
      await tester.tap(find.byKey(const Key('lock_biometric')));
      await drain(tester);
      expect(lock.locked.value, isFalse);
    });
  });

  group('PIN setup', () {
    Future<AppLockSetupController> pumpSetup(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = (await tester.runAsync(() async {
        final lock = lockService();
        await Future<void>.delayed(Duration.zero);
        return Get.put<AppLockSetupController>(
          AppLockSetupController(lock: lock),
        );
      }))!;
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(360, 640),
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: const Locale('bn'),
            home: const AppLockSetupPage(),
          ),
        ),
      );
      await drain(tester);
      return c;
    }

    Future<void> type(WidgetTester tester, String pin) async {
      for (final d in pin.split('')) {
        await tester.tap(find.byKey(Key('pin_key_$d')));
        await tester.pump();
      }
      await drain(tester);
    }

    testWidgets('4-digit PIN with OK, mismatch, then saved', (tester) async {
      final c = await pumpSetup(tester);
      expect(find.text('নতুন পিন দিন'), findsOneWidget);
      expect(find.byKey(const Key('lock_setup_warning')), findsOneWidget);
      await type(tester, '123');
      expect(find.byKey(const Key('lock_setup_ok')), findsNothing);
      await type(tester, '4');
      await tester.tap(find.byKey(const Key('lock_setup_ok')));
      await drain(tester);
      expect(find.text('পিনটি আবার দিন'), findsOneWidget);
      await type(tester, '1235');
      expect(find.text('দুটি পিন মেলেনি — আবার দিন'), findsOneWidget);
      expect(c.step.value, PinStep.create);

      await type(tester, '123456'); // 6 digits submit by themselves.
      await type(tester, '123456');
      expect(c.done.value, isTrue);
      expect(c.lock.enabled.value, isTrue);
      expect(c.lock.biometricEnabled.value, isTrue);
      expect(await tester.runAsync(() => c.lock.checkPin('123456')), isTrue);
    });

    testWidgets('changing asks for the current PIN first', (tester) async {
      await tester.runAsync(() async {
        final lock = lockService();
        await lock.setPin('2580');
        await Get.delete<AppLockService>(force: true);
      });
      // A fresh service sees the saved PIN.
      final c = await pumpSetup(tester);
      expect(c.step.value, PinStep.current);
      await type(tester, '0000');
      expect(find.text('ভুল পিন'), findsOneWidget);
      await type(tester, '2580');
      expect(c.step.value, PinStep.create);
    });
  });

  testWidgets('privacy page: every section in bn, en parity', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ScreenUtilInit(
        designSize: const Size(360, 740),
        builder: (_, _) => GetMaterialApp(
          translations: AppTranslations(),
          locale: const Locale('bn'),
          home: const PrivacyPolicyPage(webUrl: 'https://example.org/p'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('আপনার ফোনে যা থাকে'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(
      find.byKey(const Key('privacy_web')),
      300,
      scrollable: find.byType(Scrollable).first,
    );

    for (final prefix in [
      'settings.',
      'lock.',
      'lock_setup.',
      'export.',
      'policy.',
    ]) {
      final bn = AppTranslations.bnStrings.keys.where(
        (k) => k.startsWith(prefix),
      );
      final en = AppTranslations.enStrings.keys.where(
        (k) => k.startsWith(prefix),
      );
      expect(bn.toSet(), en.toSet(), reason: prefix);
    }
    for (final s in PrivacyPolicyPage.sections) {
      expect(AppTranslations.enStrings['policy.$s.body'], isNotNull, reason: s);
    }
  });

  test('confirm word: bn or en, case and spaces ignored', () {
    expect(SettingsController.isConfirmWord('মুছুন'), isTrue);
    expect(SettingsController.isConfirmWord(' delete '), isTrue);
    expect(SettingsController.isConfirmWord('DELETE'), isTrue);
    expect(SettingsController.isConfirmWord('del'), isFalse);
  });
}
