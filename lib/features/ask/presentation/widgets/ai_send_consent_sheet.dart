import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';

/// Shown once before the first "Ask AI": exactly what leaves the phone.
/// True = the user agreed.
Future<bool> showAiConsentSheet(BuildContext context) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const _ConsentSheet(),
  );
  return ok ?? false;
}

class _ConsentSheet extends StatelessWidget {
  const _ConsentSheet();

  @override
  Widget build(BuildContext context) {
    Widget point(IconData icon, String key, {Color? color}) => Padding(
      padding: EdgeInsets.only(bottom: 10.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20.r, color: color ?? AppColors.primary),
          SizedBox(width: 10.w),
          Expanded(
            child: Text(
              key.tr,
              style: AppFonts.style(fontSize: 14.sp, height: 1.45),
            ),
          ),
        ],
      ),
    );

    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('ask_consent_sheet'),
        padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'ask.consent_title'.tr,
              style: AppFonts.style(
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 14.h),
            point(Icons.chat_bubble_outline_rounded, 'ask.consent_question'),
            point(Icons.description_outlined, 'ask.consent_papers'),
            point(Icons.password_rounded, 'ask.consent_masked'),
            point(
              Icons.block_rounded,
              'ask.consent_never',
              color: AppColors.danger,
            ),
            point(Icons.cloud_off_outlined, 'ask.consent_not_stored'),
            SizedBox(height: 8.h),
            FilledButton(
              key: const Key('ask_consent_ok'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('ask.consent_ok'.tr),
            ),
            SizedBox(height: 4.h),
            TextButton(
              key: const Key('ask_consent_cancel'),
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('common.cancel'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
