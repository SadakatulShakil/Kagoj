import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/user_pref_service.dart';
import 'app_translations.dart';

/// Owns the current language. `AppFonts.family` follows `Get.locale`, so
/// changing the locale also swaps AnekBangla ⇄ Outfit.
class LocaleController extends GetxController {
  LocaleController({String? initialLanguage})
    : language = (initialLanguage ?? UserPrefService().appLanguage).obs;

  final RxString language;

  bool get isBangla => language.value == AppTranslations.bn;
  Locale get locale => Locale(language.value);

  Future<void> setLanguage(String code) async {
    if (!AppTranslations.supportedLanguages.contains(code) ||
        code == language.value) {
      return;
    }
    language.value = code;
    await UserPrefService().setAppLanguage(code);
    await Get.updateLocale(Locale(code));
  }

  Future<void> toggle() =>
      setLanguage(isBangla ? AppTranslations.en : AppTranslations.bn);
}
