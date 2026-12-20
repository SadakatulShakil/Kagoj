# theme_fonts.md — universal theme, colors, fonts, screenutil

Single source of truth for color + font. Change the app's font or palette here and
it propagates everywhere.

## 1. Colors — `core/theme/app_theme_colors.dart`
```dart
import 'package:flutter/material.dart';

class AppColors {
  AppColors._();
  // Brand
  static const Color primary       = Color(0xFF5F9E43); // TODO brand
  static const Color primaryDark   = Color(0xFF678042);
  static const Color accent        = Color(0xFF9BB673);
  static const Color navy          = Color(0xFF2E3F4F); // headings on light
  // Surfaces (light)
  static const Color scaffoldLight = Color(0xFFF2F4F1);
  static const Color cardLight     = Color(0xFFFFFFFF);
  static const Color dividerLight  = Color(0xFFE3E7E0);
  // Surfaces (dark)
  static const Color scaffoldDark  = Color(0xFF121712);
  static const Color cardDark      = Color(0xFF1C241B);
  static const Color dividerDark   = Color(0xFF2A332A);
  // Text
  static const Color textPrimaryLight   = Color(0xFF1E2A18);
  static const Color textSecondaryLight = Color(0xFFB1BDA0);
  static const Color textPrimaryDark    = Color(0xFFF1F5EE);
  static const Color textSecondaryDark  = Color(0xFFA9B6A2);
  // Semantic
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFF2A93B);
  static const Color danger  = Color(0xFFE0533D);
  static const Color info    = Color(0xFF3B82C4);
}
```
Optionally add a `FigmaColors` class holding the raw design-token palette.

## 2. Fonts — `core/theme/app_fonts.dart` (THE one knob)
```dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AppFonts {
  AppFonts._();
  static const String banglaFamily  = 'AnekBangla';  // change here to swap bn font
  static const String englishFamily = 'Outfit';      // change here to swap en font

  static String familyFor(String? lang) => lang == 'en' ? englishFamily : banglaFamily;
  static String get family => familyFor(Get.locale?.languageCode);

  /// Build any custom TextStyle THROUGH this so it always carries the font.
  static TextStyle style({
    TextStyle? textStyle, Color? color, double? fontSize, FontWeight? fontWeight,
    FontStyle? fontStyle, double? letterSpacing, double? height,
    TextDecoration? decoration, List<Shadow>? shadows,
  }) {
    final base = TextStyle(
      fontFamily: family, color: color, fontSize: fontSize, fontWeight: fontWeight,
      fontStyle: fontStyle, letterSpacing: letterSpacing, height: height,
      decoration: decoration, shadows: shadows,
    );
    return textStyle == null ? base : textStyle.merge(base);
  }

  static TextTheme textTheme([TextTheme? base]) =>
      (base ?? const TextTheme()).apply(fontFamily: family);
}
```

## 3. ThemeData — `core/theme/app_theme.dart`
Both light and dark MUST set `fontFamily` AND route every text surface through
`AppFonts` (textTheme, primaryTextTheme, dialogTheme, snackBarTheme) — that's what
makes the font universal, including Material overlays.
```dart
import 'package:flutter/material.dart';
import 'app_fonts.dart';
import 'app_theme_colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark  => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final isDark = b == Brightness.dark;
    final baseText = isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary, brightness: b,
      primary: AppColors.primary, secondary: AppColors.accent,
      surface: isDark ? AppColors.cardDark : AppColors.cardLight,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: isDark ? AppColors.scaffoldDark : AppColors.scaffoldLight,
      fontFamily: AppFonts.family,
      textTheme: AppFonts.textTheme(baseText),
      primaryTextTheme: AppFonts.textTheme(
          isDark ? ThemeData.dark().primaryTextTheme : ThemeData.light().primaryTextTheme),
      dialogTheme: DialogThemeData(
        titleTextStyle: baseText.titleLarge?.copyWith(
            fontFamily: AppFonts.family,
            color: isDark ? AppColors.textPrimaryDark : AppColors.navy),
        contentTextStyle: baseText.bodyMedium?.copyWith(
            fontFamily: AppFonts.family,
            color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight),
      ),
      snackBarTheme: SnackBarThemeData(
        contentTextStyle: baseText.titleMedium?.copyWith(
            fontFamily: AppFonts.family, color: Colors.white),
      ),
      dividerColor: isDark ? AppColors.dividerDark : AppColors.dividerLight,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.scaffoldDark : AppColors.scaffoldLight,
        foregroundColor: isDark ? AppColors.textPrimaryDark : AppColors.navy,
        elevation: 0, centerTitle: false,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary, foregroundColor: Colors.white, elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
```

## 4. ThemeController — `core/theme/theme_controller.dart`
```dart
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends GetxController {
  static const _themeKey = 'isDarkMode';
  final themeMode = ThemeMode.light.obs;
  bool get isDark => themeMode.value == ThemeMode.dark;

  @override
  void onInit() { super.onInit(); _load(); }

  void toggleTheme(bool isDark) async {
    themeMode.value = isDark ? ThemeMode.dark : ThemeMode.light;
    (await SharedPreferences.getInstance()).setBool(_themeKey, isDark);
    Get.changeThemeMode(themeMode.value);
  }

  Future<void> _load() async {
    final dark = (await SharedPreferences.getInstance()).getBool(_themeKey) ?? false;
    themeMode.value = dark ? ThemeMode.dark : ThemeMode.light;
    Get.changeThemeMode(themeMode.value);
  }
}
```

## 5. Universal-font checklist (why it sometimes only works on some screens)
- `AppTheme` sets `fontFamily` + textTheme/primaryTextTheme/dialog/snackbar ✔
- `GetMaterialApp.builder` wraps routes in `DefaultTextStyle.merge(fontFamily:
  AppFonts.family)` (see bootstrap) ✔
- **Audit** `lib/` for anything that bypasses it: literal `fontFamily:`,
  `GoogleFonts.`, nested `Theme(...)`/`MaterialApp(...)`, or `Get.snackbar/dialog`
  styles without a family → route them through `AppFonts`.
- Plain `TextStyle(fontSize/color)` with default `inherit:true` already inherits —
  leave those.
- Cold-restart after enabling bundled fonts.

## 6. flutter_screenutil
- Wrap `GetMaterialApp` in `ScreenUtilInit(designSize: Size(w,h), minTextAdapt: true)`.
- Use `.w .h .r .sp` for all on-screen dimensions.
- **Exception:** widgets rendered off-screen (PDF `captureFromWidget`) must use
  fixed logical sizes — no MediaQuery there.
