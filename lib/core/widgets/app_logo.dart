import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../theme/app_fonts.dart';
import '../theme/app_theme_colors.dart';

/// Brand mark: the app icon (`assets/images/app_logo.png`, same art as the
/// launcher icon) + the localized app name.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88, this.showName = true});

  static const asset = 'assets/images/app_logo.png';

  /// Icon edge in design units (scaled with `.r`).
  final double size;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tile = size.r;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          asset,
          key: const Key('app_logo'),
          width: tile,
          height: tile,
          filterQuality: FilterQuality.medium,
          // The name below says it; alone (lock screen) it's the app's mark.
          excludeFromSemantics: showName,
          semanticLabel: showName ? null : 'app.name'.tr,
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
