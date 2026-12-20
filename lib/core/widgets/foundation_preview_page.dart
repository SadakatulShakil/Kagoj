import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../error/app_exception.dart';
import '../localization/app_translations.dart';
import '../localization/locale_controller.dart';
import '../responsive/responsive_layout.dart';
import '../theme/app_fonts.dart';
import '../theme/theme_controller.dart';
import '../utils/bangla_number.dart';
import 'state_views.dart';

/// TEMPORARY home until phase 3 (splash + onboarding) — lets you eyeball
/// fonts, theme, language switching and the shared state widgets on device.
class FoundationPreviewPage extends StatelessWidget {
  const FoundationPreviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = Get.find<LocaleController>();
    final theme = Get.find<ThemeController>();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text('preview.title'.tr)),
      body: MaxWidthBox(
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            Text(
              'app.tagline'.tr,
              style: AppFonts.style(
                textStyle: textTheme.headlineSmall,
                fontSize: 22.sp,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 4.h),
            Text(
              '${'preview.sample_number'.tr}: ${BanglaNumber.taka(125050)} · '
              '${BanglaNumber.date(DateTime(2026, 12, 20))}',
              style: AppFonts.style(fontSize: 14.sp),
            ),
            SizedBox(height: 20.h),
            _Section(
              title: 'common.language'.tr,
              child: Obx(
                () => SegmentedButton<String>(
                  segments: [
                    ButtonSegment(
                      value: AppTranslations.bn,
                      label: Text('common.bangla'.tr),
                    ),
                    ButtonSegment(
                      value: AppTranslations.en,
                      label: Text('common.english'.tr),
                    ),
                  ],
                  selected: {locale.language.value},
                  onSelectionChanged: (s) => locale.setLanguage(s.first),
                ),
              ),
            ),
            _Section(
              title: 'common.theme'.tr,
              child: Obx(
                () => SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.system,
                      label: Text('theme.system'.tr),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text('theme.light'.tr),
                    ),
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text('theme.dark'.tr),
                    ),
                  ],
                  selected: {theme.themeMode.value},
                  onSelectionChanged: (s) => theme.setThemeMode(s.first),
                ),
              ),
            ),
            _Section(
              title: 'preview.states'.tr,
              child: Column(
                children: [
                  const _StateCard(
                    child: LoadingView(messageKey: 'common.loading'),
                  ),
                  const _StateCard(child: EmptyView()),
                  _StateCard(
                    child: ErrorView(
                      error: const NetworkException(),
                      onRetry: () {},
                    ),
                  ),
                  _StateCard(child: OfflineView(onRetry: () {})),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 20.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppFonts.style(fontSize: 15.sp, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 8.h),
          child,
        ],
      ),
    );
  }
}

class _StateCard extends StatelessWidget {
  const _StateCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Card(
        child: SizedBox(height: 300.h, child: child),
      ),
    );
  }
}
