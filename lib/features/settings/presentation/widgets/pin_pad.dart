import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';

/// Filled / empty dots for the digits typed so far.
class PinDots extends StatelessWidget {
  const PinDots({
    super.key,
    required this.length,
    required this.filled,
    this.error = false,
  });

  final int length;
  final int filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error ? AppColors.danger : AppColors.primary;
    return Row(
      key: const Key('pin_dots'),
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: EdgeInsets.symmetric(horizontal: 8.w),
            width: 14.r,
            height: 14.r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? color : Colors.transparent,
              border: Border.all(color: color, width: 1.5),
            ),
          ),
      ],
    );
  }
}

/// 3×4 number pad (digits shown in the current language). [extra] sits
/// bottom-left (fingerprint / OK); bottom-right is backspace.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.extra,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final Widget? extra;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget key(String d) => _PadButton(
      key: Key('pin_key_$d'),
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              onDigit(d);
            }
          : null,
      child: Text(
        BanglaNumber.localizeDigits(d),
        style: AppFonts.style(fontSize: 26.sp, fontWeight: FontWeight.w500),
      ),
    );
    Widget row(List<Widget> c) =>
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: c);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 320.r),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          row([key('1'), key('2'), key('3')]),
          row([key('4'), key('5'), key('6')]),
          row([key('7'), key('8'), key('9')]),
          row([
            SizedBox.square(dimension: 72.r, child: extra),
            key('0'),
            _PadButton(
              key: const Key('pin_backspace'),
              onTap: enabled ? onBackspace : null,
              child: Icon(
                Icons.backspace_outlined,
                semanticLabel: 'lock.backspace'.tr,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(6.r),
      child: SizedBox.square(
        dimension: 64.r,
        child: Material(
          type: MaterialType.circle,
          color: Theme.of(context).colorScheme.surfaceContainerHighest
              .withValues(alpha: onTap == null ? 0.3 : 0.7),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}
