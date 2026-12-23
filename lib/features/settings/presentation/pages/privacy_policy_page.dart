import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../domen/controllers/settings_controller.dart';

/// `/privacy`: the policy in the app's language. Works offline. A web copy
/// (Remote Config `privacy_policy_url`) is linked when set.
class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key, this.webUrl});

  /// Defaults to Remote Config.
  final String? webUrl;

  static const sections = [
    'device',
    'ai',
    'ask',
    'services',
    'purchases',
    'drive',
    'security',
    'delete',
    'age',
    'changes',
  ];

  @override
  Widget build(BuildContext context) {
    final url = webUrl ?? RemoteConfigService().privacyUrl;
    return Scaffold(
      appBar: AppBar(title: Text('settings.privacy'.tr)),
      body: MaxWidthBox(
        child: ListView(
          key: const Key('privacy_list'),
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 32.h),
          children: [
            Text(
              'policy.intro'.tr,
              style: AppFonts.style(fontSize: 14.sp, height: 1.55),
            ),
            for (final s in sections) ...[
              SizedBox(height: 18.h),
              Text(
                'policy.$s.title'.tr,
                style: AppFonts.style(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                'policy.$s.body'.tr,
                style: AppFonts.style(fontSize: 14.sp, height: 1.55),
              ),
            ],
            SizedBox(height: 18.h),
            Text('policy.updated'.tr, style: AppFonts.style(fontSize: 12.sp)),
            if (url.isNotEmpty) ...[
              SizedBox(height: 12.h),
              OutlinedButton.icon(
                key: const Key('privacy_web'),
                onPressed: () => Get.isRegistered<SettingsController>()
                    ? Get.find<SettingsController>().openPrivacyWeb()
                    : null,
                icon: const Icon(Icons.open_in_new_rounded),
                label: Text('policy.open_web'.tr),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
