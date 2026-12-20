import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../domen/controllers/onboarding_controller.dart';
import 'onboarding_step_layout.dart';

class PrivacyStep extends StatelessWidget {
  const PrivacyStep({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<OnboardingController>();
    final theme = Theme.of(context);
    return OnboardingStepLayout(
      icon: Icons.shield_rounded,
      title: 'privacy.title'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InfoRow(icon: Icons.lock_rounded, body: 'privacy.on_device'.tr),
          InfoRow(icon: Icons.auto_awesome_rounded, body: 'privacy.gemini'.tr),
          InfoRow(icon: Icons.cloud_done_rounded, body: 'privacy.drive'.tr),
          InfoRow(
            icon: Icons.delete_outline_rounded,
            body: 'privacy.delete'.tr,
          ),
          SizedBox(height: 4.h),
          Obx(
            () => Material(
              color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14.r),
                side: BorderSide(
                  color: c.showAgeError.value
                      ? AppColors.danger
                      : theme.dividerColor,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: CheckboxListTile(
                key: const Key('age_checkbox'),
                value: c.ageConfirmed.value,
                onChanged: (v) => c.setAgeConfirmed(v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.symmetric(horizontal: 8.w),
                title: Text(
                  'privacy.age_confirm'.tr,
                  style: AppFonts.style(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
          Obx(
            () => AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: c.showAgeError.value
                  ? Padding(
                      padding: EdgeInsets.only(top: 8.h, left: 4.w),
                      child: Text(
                        'privacy.age_required'.tr,
                        style: AppFonts.style(
                          fontSize: 13.sp,
                          color: AppColors.danger,
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }
}
