import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/utils/bangla_number.dart';

/// Pill dots; the active one stretches. Announces "Step x of n" to
/// screen readers (with Bangla digits in bn).
class StepIndicator extends StatelessWidget {
  const StepIndicator({super.key, required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = 'onboarding.step_of'.trParams({
      'current': BanglaNumber.localizeDigits('${current + 1}'),
      'total': BanglaNumber.localizeDigits('$total'),
    });
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              margin: EdgeInsets.symmetric(horizontal: 3.w),
              width: i == current ? 24.w : 8.w,
              height: 8.r,
              decoration: BoxDecoration(
                color: i <= current
                    ? scheme.primary
                    : scheme.primary.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(4.r),
              ),
            ),
        ],
      ),
    );
  }
}
