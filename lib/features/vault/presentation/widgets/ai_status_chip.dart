import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../database/enums.dart';

/// Small coloured pill with the paper's AI reading state.
class AiStatusChip extends StatelessWidget {
  const AiStatusChip({super.key, required this.status});

  final AiStatus status;

  static Color colorOf(AiStatus status) => switch (status) {
    AiStatus.done => AppColors.success,
    AiStatus.failed => AppColors.danger,
    AiStatus.waitingQuota => AppColors.warning,
    AiStatus.processing => AppColors.info,
    AiStatus.pending || AiStatus.none => AppColors.offline,
  };

  @override
  Widget build(BuildContext context) {
    final color = colorOf(status);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(
        status.labelKey.tr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppFonts.style(
          fontSize: 11.sp,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
