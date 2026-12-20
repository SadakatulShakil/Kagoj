import 'package:flutter/material.dart';

/// All color tokens. Change the palette here only.
///
/// Concept: "paper" — deep teal ink, amber rubber-stamp accent, warm
/// off-white paper background.
class AppColors {
  AppColors._();

  // Brand
  static const Color primary = Color(0xFF1F6F5C); // deep teal ink
  static const Color primaryDark = Color(0xFF14503F);
  static const Color primaryLight = Color(
    0xFF6FB8A3,
  ); // primary on dark surfaces
  static const Color accent = Color(0xFFE8A33D); // amber stamp
  static const Color navy = Color(0xFF1F2D3A); // headings on light

  // Surfaces (light)
  static const Color scaffoldLight = Color(0xFFF7F5F0);
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color dividerLight = Color(0xFFE6E2D8);

  // Surfaces (dark)
  static const Color scaffoldDark = Color(0xFF111614);
  static const Color cardDark = Color(0xFF1A211E);
  static const Color dividerDark = Color(0xFF2A3330);

  // Text
  static const Color textPrimaryLight = Color(0xFF1C2421);
  static const Color textSecondaryLight = Color(0xFF66716C);
  static const Color textPrimaryDark = Color(0xFFEEF3F0);
  static const Color textSecondaryDark = Color(0xFFA3AFAA);

  // Semantic
  static const Color success = Color(0xFF2E9D5B);
  static const Color warning = Color(0xFFE8A33D);
  static const Color danger = Color(0xFFD9483B);
  static const Color info = Color(0xFF3B7FC4);
  static const Color offline = Color(0xFF5A6570);
}
