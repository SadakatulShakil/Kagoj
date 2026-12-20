import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/user_pref_service.dart';

/// System / light / dark, persisted. System is the default.
class ThemeController extends GetxController {
  ThemeController({ThemeMode? initialMode})
    : themeMode = (initialMode ?? UserPrefService().themeMode).obs;

  final Rx<ThemeMode> themeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == themeMode.value) return;
    themeMode.value = mode;
    await UserPrefService().setThemeMode(mode);
  }
}
