import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/services/permission_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';

/// "Notifications are off — Turn on". Hidden while granted (or unknown).
/// Re-checks when the app resumes (the user may have changed it in
/// settings). Asks the OS, or opens settings once permanently denied.
class NotificationPermissionBanner extends StatefulWidget {
  const NotificationPermissionBanner({super.key, this.permissions});

  /// Defaults to [PermissionService]; tests pass a fake.
  final PermissionService? permissions;

  @override
  State<NotificationPermissionBanner> createState() =>
      _NotificationPermissionBannerState();
}

class _NotificationPermissionBannerState
    extends State<NotificationPermissionBanner>
    with WidgetsBindingObserver {
  late final PermissionService _permissions =
      widget.permissions ?? const PermissionService();
  AppPermissionStatus? _status;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final s = await _permissions.notificationStatus();
    if (mounted) setState(() => _status = s);
  }

  Future<void> _turnOn() async {
    setState(() => _busy = true);
    if (_status == AppPermissionStatus.permanentlyDenied) {
      await _permissions.openSettings(); // Re-checked on resume.
    } else {
      final s = await _permissions.requestNotifications();
      if (mounted) setState(() => _status = s);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    if (s == null || s == AppPermissionStatus.granted) {
      return const SizedBox.shrink();
    }
    return Card(
      key: const Key('notif_banner'),
      margin: EdgeInsets.zero,
      color: AppColors.warning.withValues(alpha: 0.14),
      elevation: 0,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12.w, 8.h, 4.w, 8.h),
        child: Row(
          children: [
            Icon(
              Icons.notifications_off_outlined,
              color: AppColors.warning,
              size: 22.r,
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                'reminder.notif_off'.tr,
                style: AppFonts.style(fontSize: 13.sp, height: 1.4),
              ),
            ),
            TextButton(
              key: const Key('notif_banner_on'),
              onPressed: _busy ? null : _turnOn,
              child: Text(
                (s == AppPermissionStatus.permanentlyDenied
                        ? 'notification.open_settings'
                        : 'reminder.notif_turn_on')
                    .tr,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
