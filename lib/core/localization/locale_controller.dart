import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/user_pref_service.dart';
import 'app_translations.dart';

/// Owns the current language. `AppFonts.family` follows `Get.locale`, so
/// changing the locale also swaps AnekBangla ⇄ Outfit.
class LocaleController extends GetxController {
  LocaleController({
    String? initialLanguage,
    Future<void> Function(Locale locale)? applyLocale,
  }) : language = (initialLanguage ?? UserPrefService().appLanguage).obs,
       _applyLocale = applyLocale ?? Get.updateLocale;

  final RxString language;

  /// How the new locale reaches GetX. Production: `Get.updateLocale`, which
  /// also force-rebuilds every route. Tests inject a plain setter because
  /// that forced reassemble isn't allowed inside the widget-test binding.
  final Future<void> Function(Locale locale) _applyLocale;

  bool get isBangla => language.value == AppTranslations.bn;
  Locale get locale => Locale(language.value);

  Future<void> setLanguage(String code) async {
    if (!AppTranslations.supportedLanguages.contains(code) ||
        code == language.value) {
      return;
    }
    language.value = code;
    await UserPrefService().setAppLanguage(code);
    await _applyLocale(Locale(code));
  }

  Future<void> toggle() =>
      setLanguage(isBangla ? AppTranslations.en : AppTranslations.bn);
}
