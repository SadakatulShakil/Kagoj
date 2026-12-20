import 'package:get/get.dart';
import 'package:intl/intl.dart';

/// Locale-aware number/date/currency display. Storage is always Western
/// digits; convert only at the UI edge.
class BanglaNumber {
  BanglaNumber._();

  static const _western = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  static const _bangla = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

  static bool get _isBn => (Get.locale?.languageCode ?? 'bn') == 'bn';

  /// "2026" → "২০২৬". Non-digit characters are kept.
  static String toBanglaDigits(String input) {
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final i = _western.indexOf(ch);
      buf.write(i == -1 ? ch : _bangla[i]);
    }
    return buf.toString();
  }

  /// "২০২৬" → "2026". Use when parsing user input typed with a Bangla keyboard.
  static String toWesternDigits(String input) {
    final buf = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final i = _bangla.indexOf(ch);
      buf.write(i == -1 ? ch : _western[i]);
    }
    return buf.toString();
  }

  /// Digits in the current (or given) locale.
  static String localizeDigits(String input, {String? lang}) =>
      (lang ?? (_isBn ? 'bn' : 'en')) == 'bn' ? toBanglaDigits(input) : input;

  /// Grouped number: 1234567 → "১২,৩৪,৫৬৭" (bn, South-Asian grouping) or
  /// "1,234,567" (en).
  static String number(num value, {String? lang, int decimals = 0}) {
    final code = lang ?? (_isBn ? 'bn' : 'en');
    final pattern = decimals == 0 ? '#,##,##0' : '#,##,##0.${'0' * decimals}';
    final formatted = code == 'bn'
        ? NumberFormat(pattern, 'en').format(value)
        : NumberFormat(
            decimals == 0 ? '#,##0' : '#,##0.${'0' * decimals}',
            'en',
          ).format(value);
    return localizeDigits(formatted, lang: code);
  }

  /// Taka from poisha (minor units): 125050 → "৳১,২৫০.৫০".
  static String taka(int poisha, {String? lang}) {
    final hasFraction = poisha % 100 != 0;
    final value = poisha / 100;
    return '৳${number(value, lang: lang, decimals: hasFraction ? 2 : 0)}';
  }

  /// Date in the current locale, e.g. "২০ ডিসেম্বর ২০২৬" / "20 Dec 2026".
  /// Requires `initializeDateFormatting` (done in `main`).
  static String date(
    DateTime value, {
    String? lang,
    String pattern = 'd MMMM y',
  }) {
    final code = lang ?? (_isBn ? 'bn' : 'en');
    final formatted = DateFormat(pattern, code).format(value);
    return localizeDigits(formatted, lang: code);
  }
}

extension BanglaDigitsX on Object {
  /// `42.localized` → "৪২" in bn.
  String get localized => BanglaNumber.localizeDigits(toString());
}
