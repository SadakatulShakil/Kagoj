import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/theme/app_fonts.dart';
import 'package:kagoj/core/utils/bangla_number.dart';
import 'package:kagoj/database/enums.dart';

void main() {
  group('translations parity', () {
    test('bn and en have exactly the same keys', () {
      final bn = AppTranslations.bnStrings.keys.toSet();
      final en = AppTranslations.enStrings.keys.toSet();
      expect(bn.difference(en), isEmpty, reason: 'missing in en');
      expect(en.difference(bn), isEmpty, reason: 'missing in bn');
    });

    test('no empty values', () {
      for (final map in [
        AppTranslations.bnStrings,
        AppTranslations.enStrings,
      ]) {
        for (final e in map.entries) {
          expect(e.value.trim(), isNotEmpty, reason: e.key);
        }
      }
    });

    test('placeholders match between languages', () {
      final ph = RegExp(r'@\w+');
      for (final key in AppTranslations.bnStrings.keys) {
        final bn = ph
            .allMatches(AppTranslations.bnStrings[key]!)
            .map((m) => m[0])
            .toSet();
        final en = ph
            .allMatches(AppTranslations.enStrings[key]!)
            .map((m) => m[0])
            .toSet();
        expect(bn, en, reason: key);
      }
    });

    test('every enum label key exists', () {
      final keys = [
        ...PaperType.values.map((t) => t.labelKey),
        ...AiStatus.values.map((s) => s.labelKey),
      ];
      for (final k in keys) {
        expect(AppTranslations.bnStrings, contains(k), reason: k);
      }
    });
  });

  group('BanglaNumber', () {
    setUpAll(() async {
      await initializeDateFormatting('bn');
      await initializeDateFormatting('en');
    });
    tearDown(() => Get.locale = null);

    test('digit conversion both ways', () {
      expect(BanglaNumber.toBanglaDigits('Tk 1,250.50'), 'Tk ১,২৫০.৫০');
      expect(BanglaNumber.toWesternDigits('০১৭১২৩৪৫৬৭৮'), '01712345678');
    });

    test('South-Asian grouping in bn, western in en', () {
      expect(BanglaNumber.number(1234567, lang: 'bn'), '১২,৩৪,৫৬৭');
      expect(BanglaNumber.number(1234567, lang: 'en'), '1,234,567');
    });

    test('taka from poisha', () {
      expect(BanglaNumber.taka(125050, lang: 'bn'), '৳১,২৫০.৫০');
      expect(BanglaNumber.taka(50000, lang: 'en'), '৳500');
    });

    test('dates localize month names and digits', () {
      final d = DateTime(2026, 12, 20);
      expect(BanglaNumber.date(d, lang: 'en'), '20 December 2026');
      expect(BanglaNumber.date(d, lang: 'bn'), '২০ ডিসেম্বর ২০২৬');
    });

    test('defaults to bn when no locale is set', () {
      Get.locale = null;
      expect(42.localized, '৪২');
      Get.locale = const Locale('en');
      expect(42.localized, '42');
    });
  });

  group('AppFonts', () {
    tearDown(() => Get.locale = null);

    test('AnekBangla for bn (default), Outfit for en', () {
      expect(AppFonts.familyFor('bn'), 'AnekBangla');
      expect(AppFonts.familyFor(null), 'AnekBangla');
      expect(AppFonts.familyFor('en'), 'Outfit');
      Get.locale = const Locale('en');
      expect(AppFonts.family, 'Outfit');
      expect(AppFonts.style(fontSize: 12).fontFamily, 'Outfit');
    });
  });
}
