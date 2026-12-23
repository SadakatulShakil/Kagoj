import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/error/error_reporter.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/premium/premium_service.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/services/file_storage_service.dart';
import '../../../../core/services/permission_service.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/services/user_pref_service.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../database/db_service.dart';
import '../../../../routes/app_routes.dart';
import '../../../reminders/domen/services/reminder_notification_service.dart';
import '../../data/data_wipe_service.dart';
import '../../data/export_service.dart';

enum ExportState { idle, running, done, error }

/// `/settings`. Everything is injectable for tests; defaults are the app's
/// services.
class SettingsController extends GetxController with WidgetsBindingObserver {
  SettingsController({
    LocaleController? locale,
    ThemeController? theme,
    AppLockService? lock,
    PermissionService permissions = const PermissionService(),
    UserPrefService? prefs,
    Future<ExportService> Function()? exporter,
    Future<DataWipeService> Function()? wiper,
    Future<void> Function(File zip)? share,
    Future<String> Function()? version,
    String Function()? privacyUrl,
    Future<bool> Function(Uri)? openUrl,
    void Function()? afterWipe,
  }) : locale = locale ?? Get.find<LocaleController>(),
       theme = theme ?? Get.find<ThemeController>(),
       lock = lock ?? Get.find<AppLockService>(),
       _permissions = permissions,
       _prefs = prefs ?? UserPrefService(),
       _exporter = exporter ?? _defaultExporter,
       _wiper = wiper ?? _defaultWiper,
       _share = share ?? _defaultShare,
       _version = version ?? _defaultVersion,
       _privacyUrl = privacyUrl ?? (() => RemoteConfigService().privacyUrl),
       _openUrl =
           openUrl ??
           ((u) => launchUrl(u, mode: LaunchMode.externalApplication)),
       _afterWipe =
           afterWipe ?? (() => Get.offAllNamed<void>(AppRoutes.onboarding));

  final LocaleController locale;
  final ThemeController theme;
  final AppLockService lock;
  final PermissionService _permissions;
  final UserPrefService _prefs;
  final Future<ExportService> Function() _exporter;
  final Future<DataWipeService> Function() _wiper;
  final Future<void> Function(File zip) _share;
  final Future<String> Function() _version;
  final String Function() _privacyUrl;
  final Future<bool> Function(Uri) _openUrl;
  final void Function() _afterWipe;

  final notificationsOn = RxnBool();
  final askAiConsent = false.obs;
  final appVersion = ''.obs;

  final exportState = ExportState.idle.obs;
  final exportDone = 0.obs;
  final exportTotal = 0.obs;
  ExportResult? lastExport;

  final wiping = false.obs;

  /// Translation key of the last failure (export / delete).
  final error = RxnString();

  PremiumService? get premium =>
      Get.isRegistered<PremiumService>() ? Get.find<PremiumService>() : null;

  /// Premium row: subscribers always; others only while offers are on.
  bool get showPremium {
    final s = premium;
    return s != null && (s.isPremium.value || s.showOffers);
  }

  String get privacyUrl => _privacyUrl();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    try {
      askAiConsent.value = _prefs.askAiConsent;
    } on StateError {
      // Prefs not initialised (tests).
    }
    unawaited(refreshNotifications());
    unawaited(_version().then((v) => appVersion.value = v, onError: (_) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from system settings: the toggle may have changed.
    if (state == AppLifecycleState.resumed) unawaited(refreshNotifications());
  }

  Future<void> refreshNotifications() async {
    notificationsOn.value =
        await _permissions.notificationStatus() == AppPermissionStatus.granted;
  }

  Future<void> openNotificationSettings() => _permissions.openSettings();

  // ── Appearance ────────────────────────────────────────────────────────────

  Future<void> setLanguage(String code) => locale.setLanguage(code);
  Future<void> setTheme(ThemeMode mode) => theme.setThemeMode(mode);

  // ── Security ──────────────────────────────────────────────────────────────

  /// PIN setup page; true if a PIN was saved.
  Future<bool> setUpLock() async =>
      // Routes are GetPage<dynamic>: a typed toNamed<bool> fails the route cast.
      await Get.toNamed<dynamic>(AppRoutes.lockSetup) == true;

  Future<void> disableLock() => lock.disable();
  Future<void> setBiometric(bool value) => lock.setBiometric(value);
  Future<void> setLockDelay(int seconds) => lock.setDelay(seconds);

  // ── AI ────────────────────────────────────────────────────────────────────

  Future<void> setAskAiConsent(bool value) async {
    askAiConsent.value = value;
    await _prefs.setAskAiConsent(value);
  }

  // ── Data ──────────────────────────────────────────────────────────────────

  /// Builds the ZIP and opens the share sheet.
  Future<void> export() async {
    if (exportState.value == ExportState.running) return;
    error.value = null;
    exportState.value = ExportState.running;
    exportDone.value = 0;
    exportTotal.value = 0;
    try {
      final service = await _exporter();
      final result = await service.export(
        lang: locale.language.value,
        onProgress: (done, total) {
          exportDone.value = done;
          exportTotal.value = total;
        },
      );
      lastExport = result;
      exportState.value = ExportState.done;
      await AppLockService.away(() => _share(result.file));
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'Export');
      error.value = 'settings.export_failed';
      exportState.value = ExportState.error;
    }
  }

  void resetExport() {
    if (exportState.value != ExportState.running) {
      exportState.value = ExportState.idle;
    }
  }

  /// Confirmation word: the bn or en one, either is fine.
  static bool isConfirmWord(String typed) {
    final t = typed.trim().toLowerCase();
    return t == 'মুছুন' || t == 'delete';
  }

  /// Deletes everything; true on success (then onboarding opens).
  Future<bool> deleteAll() async {
    if (wiping.value) return false;
    wiping.value = true;
    error.value = null;
    try {
      await (await _wiper()).wipeAll();
      askAiConsent.value = false;
      _afterWipe();
      return true;
    } catch (e) {
      error.value = 'settings.delete_failed';
      return false;
    } finally {
      wiping.value = false;
    }
  }

  // ── About ─────────────────────────────────────────────────────────────────

  Future<void> openPrivacyWeb() async {
    final url = privacyUrl;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme) return;
    await _openUrl(uri);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  // ── Defaults ──────────────────────────────────────────────────────────────

  static Future<Directory> _exportDir() async {
    final dir = Directory(
      p.join((await getTemporaryDirectory()).path, 'exports'),
    );
    return dir.create(recursive: true);
  }

  static Future<ExportService> _defaultExporter() async => ExportService(
    db: (await DbService.ready).db,
    files: FileStorageService(),
    tempDir: _exportDir,
  );

  static Future<DataWipeService> _defaultWiper() async => DataWipeService(
    db: (await DbService.ready).db,
    files: FileStorageService(),
    prefs: UserPrefService(),
    tempDir: _exportDir,
    afterWipe: [
      if (Get.isRegistered<AppLockService>())
        Get.find<AppLockService>().resetAfterWipe,
      if (Get.isRegistered<ThemeController>())
        () => Get.find<ThemeController>().setThemeMode(ThemeMode.system),
      // Language stays as is until onboarding asks again.
      () => UserPrefService().setAppLanguage(
        Get.find<LocaleController>().language.value,
      ),
      if (Get.isRegistered<ReminderNotificationService>())
        Get.find<ReminderNotificationService>().syncNow,
      if (Get.isRegistered<PremiumService>())
        () => Get.find<PremiumService>().check(force: true),
    ],
  );

  static Future<void> _defaultShare(File zip) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(zip.path, mimeType: 'application/zip')],
        subject: 'Kagoj',
      ),
    );
  }

  static Future<String> _defaultVersion() async {
    final info = await PackageInfo.fromPlatform();
    return '${info.version} (${info.buildNumber})';
  }
}
