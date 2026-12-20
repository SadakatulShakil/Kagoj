import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'core/localization/app_translations.dart';
import 'core/localization/locale_controller.dart';
import 'core/theme/app_fonts.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/widgets/foundation_preview_page.dart';
import 'core/widgets/state_views.dart';

class KagojApp extends StatelessWidget {
  const KagojApp({super.key, this.home});

  /// Overridable for tests. Phase 3 replaces the default with SplashPage.
  final Widget? home;

  /// Design frame: 360×800 — the small-phone baseline (360dp) we must support.
  static const Size designSize = Size(360, 800);

  @override
  Widget build(BuildContext context) {
    final localeController = Get.find<LocaleController>();
    final themeController = Get.find<ThemeController>();
    return ScreenUtilInit(
      designSize: designSize,
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, _) => Obx(() {
        // Reading .value subscribes: themes rebuild when language changes so
        // AppFonts.family (AnekBangla ⇄ Outfit) is re-resolved.
        localeController.language.value;
        return GetMaterialApp(
          title: 'Kagoj',
          onGenerateTitle: (_) => 'app.name'.tr,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: themeController.themeMode.value,
          translations: AppTranslations(),
          locale: localeController.locale,
          fallbackLocale: const Locale(AppTranslations.bn),
          home: home ?? const FoundationPreviewPage(),
          builder: (context, child) => DefaultTextStyle.merge(
            style: TextStyle(fontFamily: AppFonts.family),
            child: Column(
              children: [
                const OfflineBanner(),
                Expanded(child: child ?? const SizedBox.shrink()),
              ],
            ),
          ),
        );
      }),
    );
  }
}
