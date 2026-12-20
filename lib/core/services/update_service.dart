import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Store update check. Fail-safe: never throws, never blocks on a bug.
/// Android → Play Core in-app update. iOS → iTunes lookup version compare.
class UpdateService {
  static final UpdateService _instance = UpdateService._internal();
  factory UpdateService() => _instance;
  UpdateService._internal();

  static const _timeout = Duration(seconds: 8);

  Future<UpdateResult> checkForUpdate() async {
    try {
      if (Platform.isAndroid) return await _checkAndroid();
      if (Platform.isIOS) return await _checkIOS();
      return UpdateResult.none();
    } catch (e) {
      debugPrint('UpdateService.check: $e');
      return UpdateResult.none();
    }
  }

  Future<void> performUpdate({required String packageName}) async {
    try {
      if (Platform.isAndroid) {
        await _performAndroidUpdate(packageName);
      } else if (Platform.isIOS) {
        await _openAppStore(packageName);
      }
    } catch (e) {
      debugPrint('UpdateService.perform: $e');
    }
  }

  Future<UpdateResult> _checkAndroid() async {
    final info = await InAppUpdate.checkForUpdate().timeout(_timeout);
    // Required whenever Play reports an update — some devices report
    // updateAvailable with immediateUpdateAllowed=false; gating on that
    // silently skips updates.
    return info.updateAvailability == UpdateAvailability.updateAvailable
        ? UpdateResult.required()
        : UpdateResult.none();
  }

  Future<void> _performAndroidUpdate(String packageName) async {
    AppUpdateInfo info;
    try {
      info = await InAppUpdate.checkForUpdate().timeout(_timeout);
    } catch (_) {
      await _openPlayStore(packageName);
      return;
    }
    if (info.immediateUpdateAllowed) {
      try {
        await InAppUpdate.performImmediateUpdate();
        return;
      } catch (_) {}
    }
    if (info.flexibleUpdateAllowed) {
      try {
        final r = await InAppUpdate.startFlexibleUpdate();
        if (r == AppUpdateResult.success) {
          await InAppUpdate.completeFlexibleUpdate();
          return;
        }
      } catch (_) {}
    }
    await _openPlayStore(packageName); // last resort — never a silent no-op
  }

  Future<UpdateResult> _checkIOS() async {
    final info = await PackageInfo.fromPlatform();
    final storeVersion = await _fetchAppStoreVersion(info.packageName);
    if (storeVersion == null) return UpdateResult.none();
    return isNewer(storeVersion, info.version)
        ? UpdateResult.required(storeVersion: storeVersion)
        : UpdateResult.none();
  }

  Future<String?> _fetchAppStoreVersion(String bundleId) async {
    final resp = await http
        .get(Uri.parse('https://itunes.apple.com/lookup?bundleId=$bundleId'))
        .timeout(_timeout);
    if (resp.statusCode != 200) return null;
    final match = RegExp(r'"version"\s*:\s*"([^"]+)"').firstMatch(resp.body);
    return match?.group(1);
  }

  Future<void> _openAppStore(String bundleId) async {
    // TODO(phase 13): replace with the numeric App Store id once the app is listed.
    final uri = Uri.parse('https://apps.apple.com/app/$bundleId');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _openPlayStore(String pkg) async {
    final market = Uri.parse('market://details?id=$pkg');
    final web = Uri.parse('https://play.google.com/store/apps/details?id=$pkg');
    try {
      if (await canLaunchUrl(market)) {
        await launchUrl(market, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(web, mode: LaunchMode.externalApplication);
      }
    } catch (_) {}
  }

  /// Semantic-version compare on the first three numeric parts.
  @visibleForTesting
  static bool isNewer(String store, String current) {
    List<int> parts(String v) {
      final p = v.split('.').map((e) => int.tryParse(e) ?? 0).toList();
      while (p.length < 3) {
        p.add(0);
      }
      return p;
    }

    final a = parts(store), b = parts(current);
    for (var i = 0; i < 3; i++) {
      if (a[i] > b[i]) return true;
      if (a[i] < b[i]) return false;
    }
    return false;
  }
}

class UpdateResult {
  const UpdateResult._({required this.isUpdateRequired, this.storeVersion});
  factory UpdateResult.none() => const UpdateResult._(isUpdateRequired: false);
  factory UpdateResult.required({String? storeVersion}) =>
      UpdateResult._(isUpdateRequired: true, storeVersion: storeVersion);

  final bool isUpdateRequired;
  final String? storeVersion;
}
