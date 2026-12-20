import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domen/controllers/splash_controller.dart';

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<SplashController>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Obx(() {
          if (c.status.value == SplashStatus.dbError && c.error.value != null) {
            return ErrorView(
              error: c.error.value!,
              titleKey: 'splash.db_error_title',
              onRetry: c.retry,
            );
          }
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(),
                SizedBox(height: 8.h),
                Text(
                  'app.tagline'.tr,
                  textAlign: TextAlign.center,
                  style: AppFonts.style(
                    fontSize: 15.sp,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                SizedBox(height: 40.h),
                // Fixed-height slot so the logo doesn't jump when it appears.
                SizedBox(
                  height: 28.r,
                  child: AnimatedOpacity(
                    opacity: c.showSpinner.value ? 1 : 0,
                    duration: const Duration(milliseconds: 300),
                    child: SizedBox(
                      width: 28.r,
                      height: 28.r,
                      child: c.showSpinner.value
                          ? const CircularProgressIndicator(strokeWidth: 2.5)
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
