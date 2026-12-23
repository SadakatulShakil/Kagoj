import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../routes/app_routes.dart';

/// The first paper of a month over the free limit: it's saved and will be
/// read on the 1st — or now with Premium. Never blocks anything.
void showQuotaPaywallSheet() {
  if (Get.context == null) return;
  Get.bottomSheet<void>(
    const QuotaPaywallSheet(),
    isScrollControlled: true,
    backgroundColor: Theme.of(Get.context!).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
    ),
  );
}

class QuotaPaywallSheet extends StatelessWidget {
  const QuotaPaywallSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        key: const Key('quota_sheet'),
        padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              Icons.hourglass_top_rounded,
              size: 40.r,
              color: AppColors.warning,
            ),
            SizedBox(height: 10.h),
            Text(
              'premium.sheet_title'.tr,
              textAlign: TextAlign.center,
              style: AppFonts.style(
                fontSize: 18.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              'premium.sheet_body'.tr,
              textAlign: TextAlign.center,
              style: AppFonts.style(fontSize: 14.sp, height: 1.5),
            ),
            SizedBox(height: 18.h),
            FilledButton.icon(
              key: const Key('quota_sheet_upgrade'),
              onPressed: () {
                Navigator.of(context).pop();
                Get.toNamed<void>(AppRoutes.premium);
              },
              icon: const Icon(Icons.workspace_premium_rounded),
              label: Text('premium.upgrade'.tr),
            ),
            TextButton(
              key: const Key('quota_sheet_later'),
              onPressed: () => Navigator.of(context).pop(),
              child: Text('premium.sheet_later'.tr),
            ),
          ],
        ),
      ),
    );
  }
}
