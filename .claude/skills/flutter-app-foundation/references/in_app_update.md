# in_app_update.md — auto update (Play Store + App Store) + splash gate

`UpdateService` is fail-safe (never throws, never blocks the user on a bug).
Android uses Play Core in-app update (`in_app_update`); iOS compares the installed
version to the App Store via the public iTunes lookup API.

## `core/services/update_service.dart`
```dart
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateService {
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  Future<UpdateResult> checkForUpdate() async {
    try {
      if (Platform.isAndroid) return await _checkAndroid();
      if (Platform.isIOS) return await _checkIOS();
      return UpdateResult.none();
    } catch (e) { return UpdateResult.none(); } // fail-safe
  }

  Future<void> performUpdate({required String packageName}) async {
    try {
      if (Platform.isAndroid) { await _performAndroidUpdate(packageName); }
      else if (Platform.isIOS) { await _openAppStore(packageName); }
    } catch (e) { debugPrint('performUpdate: $e'); }
  }

  Future<UpdateResult> _checkAndroid() async {
    final info = await InAppUpdate.checkForUpdate().timeout(const Duration(seconds: 8));
    // "required" whenever Play says an update is available — regardless of
    // immediate/flexible (some devices report updateAvailable but
    // immediateUpdateAllowed=false; gating on that silently skips updates).
    return info.updateAvailability == UpdateAvailability.updateAvailable
        ? UpdateResult.required() : UpdateResult.none();
  }

  Future<void> _performAndroidUpdate(String packageName) async {
    AppUpdateInfo info;
    try { info = await InAppUpdate.checkForUpdate().timeout(const Duration(seconds: 8)); }
    catch (_) { await _openPlayStore(packageName); return; }
    if (info.immediateUpdateAllowed) {
      try { await InAppUpdate.performImmediateUpdate(); return; } catch (_) {}
    }
    if (info.flexibleUpdateAllowed) {
      try {
        final r = await InAppUpdate.startFlexibleUpdate();
        if (r == AppUpdateResult.success) { await InAppUpdate.completeFlexibleUpdate(); return; }
      } catch (_) {}
    }
    await _openPlayStore(packageName); // last resort — never leave a silent no-op
  }

  Future<UpdateResult> _checkIOS() async {
    final info = await PackageInfo.fromPlatform();
    final storeVersion = await _fetchAppStoreVersion(info.packageName);
    if (storeVersion == null) return UpdateResult.none();
    return _isNewer(storeVersion, info.version)
        ? UpdateResult.required(storeVersion: storeVersion) : UpdateResult.none();
  }

  Future<String?> _fetchAppStoreVersion(String bundleId) async {
    final resp = await http.get(
      Uri.parse('https://itunes.apple.com/lookup?bundleId=$bundleId'),
      headers: {'User-Agent': 'Mozilla/5.0'},
    ).timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) return null;
    const key = '"version":"';
    final b = resp.body; final s = b.indexOf(key);
    if (s == -1) return null;
    final vs = s + key.length; final e = b.indexOf('"', vs);
    return e == -1 ? null : b.substring(vs, e);
  }

  Future<void> _openAppStore(String pkg) async {
    final uri = Uri.parse('https://apps.apple.com/app/$pkg'); // or numeric id123456789
    if (await canLaunchUrl(uri)) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
  Future<void> _openPlayStore(String pkg) async {
    final market = Uri.parse('market://details?id=$pkg');
    final web = Uri.parse('https://play.google.com/store/apps/details?id=$pkg');
    try {
      if (await canLaunchUrl(market)) { await launchUrl(market, mode: LaunchMode.externalApplication); }
      else { await launchUrl(web, mode: LaunchMode.externalApplication); }
    } catch (_) {}
  }

  bool _isNewer(String store, String current) {
    List<int> p(String v) => v.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final a = p(store), b = p(current);
    while (a.length < 3) a.add(0); while (b.length < 3) b.add(0);
    for (var i = 0; i < 3; i++) { if (a[i] > b[i]) return true; if (a[i] < b[i]) return false; }
    return false;
  }
}

class UpdateResult {
  final bool isUpdateRequired;
  final String? storeVersion;
  const UpdateResult._({required this.isUpdateRequired, this.storeVersion});
  factory UpdateResult.none() => const UpdateResult._(isUpdateRequired: false);
  factory UpdateResult.required({String? storeVersion}) =>
      UpdateResult._(isUpdateRequired: true, storeVersion: storeVersion);
}
```

## Splash gate (where update + firebase + routing happen)
On the splash, run update-check and (post-onboarding) Firebase init **concurrently**,
then route. Sketch:
```dart
Future<void> _run() async {
  final updateFuture = UpdateService().checkForUpdate().timeout(
      const Duration(seconds: 8), onTimeout: () => UpdateResult.none())
      .catchError((_) => UpdateResult.none());
  // Only init FCM after onboarding — else the OS permission prompt appears before
  // the rationale slide.
  final firebaseFuture = UserPrefService().hasOnboarded
      ? FirebaseService().init() : Future<void>.value();

  final result = await updateFuture;
  if (!mounted) return;
  if (result.isUpdateRequired) {
    await firebaseFuture;
    if (Platform.isAndroid) {
      final info = await PackageInfo.fromPlatform();
      await UpdateService().performUpdate(packageName: info.packageName);
    } else {
      await ForceUpdateDialog.show(context, storeVersion: result.storeVersion,
          onUpdatePressed: () async {
            final info = await PackageInfo.fromPlatform();
            UpdateService().performUpdate(packageName: info.packageName);
          });
    }
    return;
  }
  await firebaseFuture;
  _route(); // !hasOnboarded→Onboarding ; !isLoggedIn→LocationGate(login) ; else LocationGate→Home
}
```
`ForceUpdateDialog` (`core/utils/force_update_dialog.dart`) = a non-dismissible
`PopScope(canPop:false)` AlertDialog with an "Update" button (localized, AppFonts +
screenutil). iOS handles app-settings return via a `WidgetsBindingObserver` resume
check if you want to re-run the gate.

Android also needs the Play Core dependency wired by `in_app_update` (no manual
Gradle usually). Test immediate-update only from a Play track (internal testing),
not a debug build.
