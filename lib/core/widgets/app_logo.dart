import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../theme/app_fonts.dart';
import '../theme/app_theme_colors.dart';

/// Placeholder brand mark: a folded-paper icon tile + the localized app name.
/// Swap for the real logo asset when it exists.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88, this.showName = true});

  /// Icon tile edge in design units (scaled with `.r`).
  final double size;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tile = size.r;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: tile,
          height: tile,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(tile * 0.28),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.25),
                blurRadius: tile * 0.3,
                offset: Offset(0, tile * 0.08),
              ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Icon(
                Icons.description_rounded,
                size: tile * 0.56,
                color: Colors.white,
              ),
              // Amber "stamp" dot — the accent of the palette.
              Positioned(
                right: tile * 0.18,
                bottom: tile * 0.18,
                child: Container(
                  width: tile * 0.2,
                  height: tile * 0.2,
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.primary,
                      width: tile * 0.03,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (showName) ...[
          SizedBox(height: 16.h),
          Text(
            'app.name'.tr,
            style: AppFonts.style(
              fontSize: 30.sp,
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.textPrimaryDark : AppColors.navy,
            ),
          ),
        ],
      ],
    );
  }
}
