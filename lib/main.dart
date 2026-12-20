import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/error/error_reporter.dart';
import 'core/localization/locale_controller.dart';
import 'core/network/network_controller.dart';
import 'core/services/user_pref_service.dart';
import 'core/theme/theme_controller.dart';
import 'database/db_service.dart';

void main() {
  runZonedGuarded<Future<void>>(() async {
    WidgetsFlutterBinding.ensureInitialized();
    if (kReleaseMode) {
      debugPrint = (String? message, {int? wrapWidth}) {};
    }

    // ── CRITICAL PATH — the first frame depends on these ────────────────────
    try {
      // Android reads android/app/google-services.json. iOS needs
      // GoogleService-Info.plist (not added yet) — failure is non-fatal.
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Firebase init failed (app continues without it): $e');
    }
    await ErrorReporter.install();

    await UserPrefService().init();
    // Cheap (in-memory tables); needed before any screen formats a date.
    await Future.wait([
      initializeDateFormatting('bn'),
      initializeDateFormatting('en'),
    ]);
    Get.put(LocaleController(), permanent: true);
    Get.put(ThemeController(), permanent: true);
    Get.put(NetworkController(), permanent: true);

    runApp(const KagojApp());

    // ── DEFERRED — after the first frame ────────────────────────────────────
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_deferredInit()),
    );
  }, ErrorReporter.zoneError);
}

Future<void> _deferredInit() async {
  // Errors are captured inside; screens await DbService.ready.
  unawaited(DbService.init().then((_) {}, onError: (_) {}));
}
