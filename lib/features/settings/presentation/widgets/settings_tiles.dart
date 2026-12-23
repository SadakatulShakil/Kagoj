import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';

class SettingsSection extends StatelessWidget {
  const SettingsSection({super.key, required this.titleKey});

  final String titleKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 4.h),
      child: Text(
        titleKey.tr,
        style: AppFonts.style(
          fontSize: 13.sp,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

/// A row showing the current choice; tap → dialog with the options.
class SettingsChoiceTile<T> extends StatelessWidget {
  const SettingsChoiceTile({
    super.key,
    required this.icon,
    required this.titleKey,
    required this.value,
    required this.options,
    required this.onChanged,
    this.translateLabels = true,
  });

  final IconData icon;
  final String titleKey;
  final T value;

  /// Value → label (a translation key unless [translateLabels] is false).
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final bool translateLabels;

  String _label(T v) {
    final l = options[v] ?? '$v';
    return translateLabels ? l.tr : l;
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(titleKey.tr),
      subtitle: Text(_label(value)),
      onTap: () async {
        final picked = await showDialog<T>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(titleKey.tr),
            children: [
              RadioGroup<T>(
                groupValue: value,
                onChanged: (v) => Navigator.of(context).pop(v),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final v in options.keys)
                      RadioListTile<T>(
                        key: Key('choice_$v'),
                        value: v,
                        title: Text(_label(v)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
        if (picked != null && picked != value) onChanged(picked);
      },
    );
  }
}
