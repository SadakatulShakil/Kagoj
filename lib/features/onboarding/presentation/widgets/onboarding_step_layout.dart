import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../../../core/responsive/breakpoints.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';

/// Shared layout for every onboarding step.
/// Phones: illustration above, content below (scrollable for 360dp / big
/// fonts). Medium+ (tablets, foldables, landscape): side by side.
class OnboardingStepLayout extends StatelessWidget {
  const OnboardingStepLayout({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.child,
    this.iconColor,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget child;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return ResponsiveLayout(
      compact: (context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24.w, 16.h, 24.w, 24.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: _Illustration(icon: icon, color: iconColor),
            ),
            SizedBox(height: 28.h),
            _Heading(title: title, subtitle: subtitle),
            SizedBox(height: 20.h),
            child,
          ],
        ),
      ),
      medium: (context) => MaxWidthBox(
        maxWidth: 960,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 16.h),
          child: Row(
            children: [
              Expanded(
                flex: 2,
                child: Center(
                  child: _Illustration(
                    icon: icon,
                    color: iconColor,
                    large: true,
                  ),
                ),
              ),
              SizedBox(width: 32.w),
              Expanded(
                flex: 3,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Heading(title: title, subtitle: subtitle),
                      SizedBox(height: 20.h),
                      ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: Breakpoints.maxContentWidth,
                        ),
                        child: child,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration({required this.icon, this.color, this.large = false});

  final IconData icon;
  final Color? color;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? Theme.of(context).colorScheme.primary;
    // Cap so the circle doesn't eat a short landscape screen.
    final size = (large ? 200.r : 132.r).clamp(96.0, 240.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: tint.withValues(alpha: 0.10),
      ),
      child: Center(
        child: Container(
          width: size * 0.62,
          height: size * 0.62,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: tint.withValues(alpha: 0.16),
          ),
          child: Icon(icon, size: size * 0.32, color: tint),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppFonts.style(
            fontSize: 24.sp,
            fontWeight: FontWeight.w700,
            height: 1.3,
            color: isDark ? AppColors.textPrimaryDark : AppColors.navy,
          ),
        ),
        if (subtitle != null) ...[
          SizedBox(height: 6.h),
          Text(
            subtitle!,
            style: AppFonts.style(
              fontSize: 14.sp,
              height: 1.5,
              color: isDark
                  ? AppColors.textSecondaryDark
                  : AppColors.textSecondaryLight,
            ),
          ),
        ],
      ],
    );
  }
}

/// Icon + title + body row used by the intro and privacy steps.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.body,
    this.title,
  });

  final IconData icon;
  final String? title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(10.r),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Icon(icon, size: 22.r, color: theme.colorScheme.primary),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null)
                  Padding(
                    padding: EdgeInsets.only(bottom: 2.h),
                    child: Text(
                      title!,
                      style: AppFonts.style(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Text(
                  body,
                  style: AppFonts.style(
                    fontSize: 14.sp,
                    height: 1.5,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
