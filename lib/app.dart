import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'core/localization/app_translations.dart';
import 'core/localization/locale_controller.dart';
import 'core/theme/app_fonts.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'core/widgets/state_views.dart';
import 'features/settings/presentation/pages/lock_screen.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';

class KagojApp extends StatelessWidget {
  const KagojApp({super.key, this.initialRoute = AppRoutes.splash});

  /// Overridable for tests.
  final String initialRoute;

  /// Design frame: 360×800 — the small-phone baseline (360dp) we must support.
  static const Size designSize = Size(360, 800);

  /// Largest screenutil scale factor allowed. Without a cap, `.w` on a
  /// 1000dp tablet is 2.8× the design value and layouts balloon/overflow;
  /// big screens get *more room* (breakpoints, MaxWidthBox), not bigger UI.
  static const double maxScale = 1.3;

  /// Design size that yields `min(screen / designSize, maxScale)` scaling.
  static Size designSizeFor(Size screen) {
    if (screen.isEmpty) return designSize;
    double axis(double screenLen, double designLen) {
      final scale = (screenLen / designLen).clamp(0.0, maxScale);
      return scale <= 0 ? designLen : screenLen / scale;
    }

    return Size(
      axis(screen.width, designSize.width),
      axis(screen.height, designSize.height),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localeController = Get.find<LocaleController>();
    final themeController = Get.find<ThemeController>();
    return ScreenUtilInit(
      designSize: designSizeFor(MediaQuery.sizeOf(context)),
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
          getPages: AppPages.pages,
          initialRoute: initialRoute,
          builder: (context, child) => DefaultTextStyle.merge(
            style: TextStyle(fontFamily: AppFonts.family),
            child: LockGate(
              child: Column(
                children: [
                  const OfflineBanner(),
                  Expanded(child: child ?? const SizedBox.shrink()),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}
