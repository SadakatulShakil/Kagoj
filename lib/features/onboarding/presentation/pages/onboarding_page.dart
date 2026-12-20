import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/localization/locale_controller.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../domen/controllers/onboarding_controller.dart';
import '../widgets/intro_step.dart';
import '../widgets/language_step.dart';
import '../widgets/notification_step.dart';
import '../widgets/privacy_step.dart';
import '../widgets/step_indicator.dart';

class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<OnboardingController>();
    final locale = Get.find<LocaleController>();
    return Obx(() {
      // Subscribe to the language so every step re-renders its strings the
      // moment the user picks a language on step 1.
      locale.language.value;
      return PopScope(
        // System back walks back through the steps; on step 1 it exits.
        canPop: c.isFirst,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) c.back();
        },
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(height: 12.h),
                StepIndicator(
                  current: c.currentIndex.value,
                  total: OnboardingController.stepCount,
                ),
                SizedBox(height: 8.h),
                Expanded(
                  child: PageView(
                    controller: c.pageController,
                    onPageChanged: c.onPageChanged,
                    // Not const: they must rebuild on language change.
                    // ignore: prefer_const_literals_to_create_immutables
                    children: [
                      // ignore: prefer_const_constructors
                      LanguageStep(),
                      // ignore: prefer_const_constructors
                      IntroStep(),
                      // ignore: prefer_const_constructors
                      PrivacyStep(),
                      // ignore: prefer_const_constructors
                      NotificationStep(),
                    ],
                  ),
                ),
                // The last step carries its own Allow / Not now buttons.
                if (!c.isLast) _BottomBar(controller: c),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.controller});

  final OnboardingController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return MaxWidthBox(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
        child: Row(
          children: [
            AnimatedOpacity(
              opacity: c.isFirst ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: TextButton(
                onPressed: c.isFirst ? null : c.back,
                child: Text(
                  'onboarding.back'.tr,
                  style: AppFonts.style(fontSize: 15.sp),
                ),
              ),
            ),
            const Spacer(),
            ElevatedButton(
              key: const Key('onboarding_next'),
              onPressed: c.next,
              style: ElevatedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 14.h),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'onboarding.next'.tr,
                    style: AppFonts.style(fontSize: 16.sp),
                  ),
                  SizedBox(width: 6.w),
                  Icon(Icons.arrow_forward_rounded, size: 18.r),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
