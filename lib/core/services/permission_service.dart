import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// App-level permission outcome (keeps permission_handler out of features).
enum AppPermissionStatus { granted, denied, permanentlyDenied }

/// Runtime permissions. Notifications now; camera/photos join in phase 4.
///
/// Subclass in tests to fake platform answers.
class PermissionService {
  const PermissionService();

  Future<AppPermissionStatus> notificationStatus() =>
      _guard(() async => _map(await Permission.notification.status));

  /// Shows the OS prompt (Android 13+ / iOS). On older Android notifications
  /// are granted at install, so this returns `granted` immediately.
  Future<AppPermissionStatus> requestNotifications() =>
      _guard(() async => _map(await Permission.notification.request()));

  /// Opens this app's system settings page. Returns false if it couldn't.
  Future<bool> openSettings() async {
    try {
      return await openAppSettings();
    } catch (e) {
      debugPrint('PermissionService.openSettings: $e');
      return false;
    }
  }

  static AppPermissionStatus _map(PermissionStatus s) {
    if (s.isGranted || s.isLimited || s.isProvisional) {
      return AppPermissionStatus.granted;
    }
    if (s.isPermanentlyDenied || s.isRestricted) {
      return AppPermissionStatus.permanentlyDenied;
    }
    return AppPermissionStatus.denied;
  }

  /// A plugin failure must never block onboarding — treat it as denied.
  static Future<AppPermissionStatus> _guard(
    Future<AppPermissionStatus> Function() body,
  ) async {
    try {
      return await body();
    } catch (e) {
      debugPrint('PermissionService: $e');
      return AppPermissionStatus.denied;
    }
  }
}
