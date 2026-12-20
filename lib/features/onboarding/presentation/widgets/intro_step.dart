import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'onboarding_step_layout.dart';

class IntroStep extends StatelessWidget {
  const IntroStep({super.key});

  @override
  Widget build(BuildContext context) {
    return OnboardingStepLayout(
      icon: Icons.auto_awesome_rounded,
      title: 'onboarding.intro_title'.tr,
      child: Column(
        children: [
          InfoRow(
            icon: Icons.photo_camera_rounded,
            title: 'onboarding.intro_capture_title'.tr,
            body: 'onboarding.intro_capture_body'.tr,
          ),
          InfoRow(
            icon: Icons.document_scanner_rounded,
            title: 'onboarding.intro_ai_title'.tr,
            body: 'onboarding.intro_ai_body'.tr,
          ),
          InfoRow(
            icon: Icons.notifications_active_rounded,
            title: 'onboarding.intro_remind_title'.tr,
            body: 'onboarding.intro_remind_body'.tr,
          ),
        ],
      ),
    );
  }
}
