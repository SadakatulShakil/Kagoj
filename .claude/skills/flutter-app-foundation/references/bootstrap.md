# bootstrap.md — main.dart (critical path vs deferred init)

The bootstrap splits work into **critical path** (must finish before the first
frame) and **deferred** (runs after the first frame via a post-frame callback), so
the splash shows instantly. Replace `your_app`.

```dart
import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/network/api_client.dart';
import 'core/network/network_controller.dart';
import 'core/services/localization_string.dart';
import 'core/services/notification_service.dart';
import 'core/services/user_pref_service.dart';
import 'core/theme/app_fonts.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/utils/firebase_option.dart';            // flutterfire configure output
import 'database_helper/db_service.dart';            // optional
import 'features/settings/domen/controllers/settings_controller.dart';
import 'features/settings/presentation/pages/splash_screen.dart';

final Completer<void> dbServiceReady = Completer<void>();   // optional (Floor)

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};    // silence logs in release
  }

  // ── CRITICAL PATH — first frame depends on these ──────────────────────────
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (e, s) {
    debugPrint('🔥 FIREBASE INIT ERROR: $e\n$s');
  }

  await UserPrefService().init();
  final savedLang = UserPrefService().appLanguage;           // defaults to 'bn'
  unawaited(ApiClient().ensureValidToken());                 // proactive refresh, never blocks

  Get.put(SettingsController());                             // lightweight, no I/O
  Get.put(ThemeController());
  Get.put(NetworkController());

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  runApp(MyApp(savedLang));

  // ── DEFERRED — after first frame ──────────────────────────────────────────
  WidgetsBinding.instance.addPostFrameCallback((_) => _deferredInit());
}

Future<void> _deferredInit() async {
  // Channels MUST exist before any push is posted (see references/notifications.md).
  try { await NotificationService().init(); } catch (e) { debugPrint('notif init: $e'); }

  // Optional offline DB (Floor).
  try {
    final db = await DBService().init();
    Get.put<DBService>(db, permanent: true);
    if (!dbServiceReady.isCompleted) dbServiceReady.complete();
  } catch (e) {
    debugPrint('DB init: $e');
    if (!dbServiceReady.isCompleted) dbServiceReady.complete();
  }

  await initializeDateFormatting('bn', null);
}

class MyApp extends StatelessWidget {
  final String savedLang;
  const MyApp(this.savedLang, {super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();
    return ScreenUtilInit(
      designSize: const Size(440, 956),     // TODO: your Figma frame size
      minTextAdapt: true,
      builder: (context, child) => Obx(
        () => GetMaterialApp(
          title: 'Your App',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeController.themeMode.value,
          translations: LocalizationString(),   // GetX Translations (bn/en keys)
          locale: Locale(savedLang),
          home: const SplashScreen(),
          // Catch-all so overlays/toasts that bypass the text theme still get the font.
          builder: (context, child) => DefaultTextStyle.merge(
            style: TextStyle(fontFamily: AppFonts.family),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
```

Key points:
- `FirebaseService().init()` (FCM permission + listeners) is **not** called here —
  it's called on the splash AFTER onboarding (so the OS permission prompt appears
  after the rationale slide). See `references/notifications.md` and
  `references/in_app_update.md` (splash gate).
- `NotificationService().init()` (channel creation only, no permission) runs in
  `_deferredInit` so channels exist early.
- The splash decides routing: onboarding → login → LocationGate → Home.
