import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/ai/ai_client.dart';
import 'core/ai/worker_ai_provider.dart';
import 'core/error/error_reporter.dart';
import 'core/localization/locale_controller.dart';
import 'core/network/network_controller.dart';
import 'core/premium/premium_api.dart';
import 'core/premium/premium_service.dart';
import 'core/premium/store_gateway.dart';
import 'core/security/app_lock_service.dart';
import 'core/services/auth_service.dart';
import 'core/services/file_storage_service.dart';
import 'core/services/remote_config_service.dart';
import 'core/services/user_pref_service.dart';
import 'core/theme/theme_controller.dart';
import 'database/db_service.dart';
import 'features/ai_queue/data/background_entry.dart';
import 'features/ai_queue/data/background_scheduler.dart';
import 'features/ai_queue/domen/services/ai_queue_service.dart';
import 'features/capture/data/share_intent_service.dart';
import 'features/reminders/domen/services/reminder_notification_service.dart';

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
    await FileStorageService().init();
    // Cheap (in-memory tables); needed before any screen formats a date.
    await Future.wait([
      initializeDateFormatting('bn'),
      initializeDateFormatting('en'),
    ]);
    Get.put(LocaleController(), permanent: true);
    // Before the first frame: a locked app never shows its content.
    Get.put(AppLockService(), permanent: true);
    Get.put(ThemeController(), permanent: true);
    final network = Get.put(NetworkController(), permanent: true);
    // The Worker picks the model; config + token are read per call.
    final worker = WorkerAiProvider(
      config: () => RemoteConfigService().ai,
      idToken: AuthService().idToken,
      isOffline: () => network.isOffline,
    );
    Get.put<AiClient>(worker, permanent: true);
    // Early, so a purchase delivered at start-up (pending / renewal) is seen.
    Get.put(
      PremiumService(
        store: InAppPurchaseGateway(),
        api: WorkerPremiumApi(worker),
        onUpgraded: _onUpgraded,
        offersEnabled: () => RemoteConfigService().ai.premiumEnabled,
      ),
      permanent: true,
    );
    // Registered early so a cold-start share is captured; it holds files
    // until the vault calls markReady().
    Get.put(ShareIntentService(), permanent: true);

    runApp(const KagojApp());

    // ── DEFERRED — after the first frame ────────────────────────────────────
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(_deferredInit()),
    );
  }, ErrorReporter.zoneError);
}

Future<void> _deferredInit() async {
  // Errors are captured inside; screens await DbService.ready.
  unawaited(
    DbService.init().then((service) {
      _startAiQueue(service);
      _startReminders(service);
    }, onError: (_) {}),
  );
  unawaited(Get.find<ShareIntentService>().start());
  // Both never throw; defaults apply until they finish.
  unawaited(RemoteConfigService().init());
  unawaited(AuthService().ensureSignedIn());
  unawaited(const AiBackgroundScheduler().initialize());
}

/// AI queue in the UI isolate (WorkManager covers the app being closed).
void _startAiQueue(DbService service) {
  Get.put(
    AiQueueService(
      db: service.db,
      runner: buildAiQueueRunner(db: service.db, client: Get.find<AiClient>()),
      network: Get.find<NetworkController>(),
    ),
    permanent: true,
  );
}

/// Reminder notifications follow the database from here on (and taps open
/// the paper once home is ready).
void _startReminders(DbService service) {
  final locale = Get.find<LocaleController>();
  Get.put(
    ReminderNotificationService(
      db: service.db,
      language: () => locale.language.value,
      languageChanges: locale.language.stream,
    ),
    permanent: true,
  );
}

/// Became premium: papers waiting for the monthly limit are read now.
Future<void> _onUpgraded() async {
  final db = (await DbService.ready).db;
  final released = await db.aiJobsDao.releaseWaitingQuota();
  ErrorReporter.log('Premium: released $released waiting job(s)');
  if (Get.isRegistered<AiQueueService>()) {
    unawaited(Get.find<AiQueueService>().kick());
  }
}
