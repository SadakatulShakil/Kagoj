import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/services/permission_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domen/controllers/onboarding_controller.dart';
import 'onboarding_step_layout.dart';

/// Rationale first; the OS prompt only appears after the user taps Allow.
class NotificationStep extends StatelessWidget {
  const NotificationStep({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<OnboardingController>();
    return OnboardingStepLayout(
      icon: Icons.notifications_active_rounded,
      iconColor: AppColors.accent,
      title: 'notification.title'.tr,
      subtitle: 'notification.body'.tr,
      child: Obx(() {
        final status = c.notificationStatus.value;
        if (status == null || status == AppPermissionStatus.granted) {
          return _Buttons(
            primaryLabel: 'notification.allow'.tr,
            onPrimary: c.allowNotifications,
            busy: c.requestingPermission.value,
            secondaryLabel: 'notification.not_now'.tr,
            onSecondary: c.skipNotifications,
          );
        }
        final permanent = status == AppPermissionStatus.permanentlyDenied;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InfoRow(
              icon: Icons.info_outline_rounded,
              body: 'notification.denied'.tr,
            ),
            _Buttons(
              primaryLabel: 'notification.start'.tr,
              onPrimary: c.finish,
              secondaryLabel: permanent
                  ? 'notification.open_settings'.tr
                  : null,
              onSecondary: permanent ? c.openSettings : null,
            ),
          ],
        );
      }),
    );
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.busy = false,
  });

  final String primaryLabel;
  final Future<void> Function() onPrimary;
  final String? secondaryLabel;
  final Future<void> Function()? onSecondary;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 8.h),
        ElevatedButton(
          onPressed: busy ? null : onPrimary,
          style: ElevatedButton.styleFrom(
            padding: EdgeInsets.symmetric(vertical: 14.h),
          ),
          child: busy
              ? SizedBox(
                  width: 20.r,
                  height: 20.r,
                  child: const CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(primaryLabel, style: AppFonts.style(fontSize: 16.sp)),
        ),
        if (secondaryLabel != null) ...[
          SizedBox(height: 8.h),
          TextButton(
            onPressed: busy ? null : onSecondary,
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 12.h),
            ),
            child: Text(
              secondaryLabel!,
              style: AppFonts.style(fontSize: 15.sp),
            ),
          ),
        ],
      ],
    );
  }
}
