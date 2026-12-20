import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/localization/app_translations.dart';
import '../../../../core/localization/locale_controller.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../domen/controllers/onboarding_controller.dart';
import 'onboarding_step_layout.dart';

class LanguageStep extends StatelessWidget {
  const LanguageStep({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<OnboardingController>();
    final locale = Get.find<LocaleController>();
    return OnboardingStepLayout(
      icon: Icons.translate_rounded,
      title: 'onboarding.language_title'.tr,
      subtitle: 'onboarding.language_subtitle'.tr,
      child: Obx(
        () => Column(
          children: [
            _LanguageCard(
              // Each option is labelled in its own script, in its own font,
              // so it reads correctly whatever the current language is.
              label: 'বাংলা',
              caption: 'Bangla',
              fontFamily: AppFonts.banglaFamily,
              selected: locale.language.value == AppTranslations.bn,
              onTap: () => c.selectLanguage(AppTranslations.bn),
            ),
            SizedBox(height: 12.h),
            _LanguageCard(
              label: 'English',
              caption: 'ইংরেজি',
              fontFamily: AppFonts.englishFamily,
              selected: locale.language.value == AppTranslations.en,
              onTap: () => c.selectLanguage(AppTranslations.en),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    required this.label,
    required this.caption,
    required this.fontFamily,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String caption;
  final String fontFamily;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final primary = theme.colorScheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? primary.withValues(alpha: 0.08)
            : theme.colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
          side: BorderSide(
            color: selected ? primary : theme.dividerColor,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 16.h),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Literal family on purpose: the one place a label must
                      // NOT follow the current locale font.
                      Text(
                        label,
                        style: TextStyle(
                          fontFamily: fontFamily,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        caption,
                        style: AppFonts.style(
                          fontSize: 13.sp,
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    key: ValueKey(selected),
                    color: selected ? primary : theme.dividerColor,
                    size: 26.r,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
