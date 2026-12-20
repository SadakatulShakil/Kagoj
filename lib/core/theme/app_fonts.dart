import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// THE one font knob. Never write a literal `fontFamily:` elsewhere.
///
/// To swap a font: change [banglaFamily]/[englishFamily] and the matching
/// `family:` in pubspec.yaml, then cold-restart.
class AppFonts {
  AppFonts._();

  static const String banglaFamily = 'AnekBangla';
  static const String englishFamily = 'Outfit';

  static String familyFor(String? lang) =>
      lang == 'en' ? englishFamily : banglaFamily;

  /// Font for the current locale (bn when unknown).
  static String get family => familyFor(Get.locale?.languageCode);

  /// Build any custom TextStyle through this so it always carries the font.
  static TextStyle style({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    double? letterSpacing,
    double? height,
    TextDecoration? decoration,
    List<Shadow>? shadows,
  }) {
    final base = TextStyle(
      fontFamily: family,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      letterSpacing: letterSpacing,
      height: height,
      decoration: decoration,
      shadows: shadows,
    );
    return textStyle == null ? base : textStyle.merge(base);
  }

  static TextTheme textTheme([TextTheme? base]) =>
      (base ?? const TextTheme()).apply(fontFamily: family);
}
