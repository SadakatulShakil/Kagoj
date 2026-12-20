/// Normalization shared by FTS indexing and querying, so both sides agree.
class SearchText {
  SearchText._();

  static const _bnDigits = '০১২৩৪৫৬৭৮৯';

  /// Anything that is not a letter, digit or combining mark splits tokens.
  static final _separator = RegExp(r'[^\p{L}\p{N}\p{M}]+', unicode: true);

  /// - drops ZWJ/ZWNJ (U+200C/U+200D) — Bangla keyboards insert them
  ///   inconsistently (e.g. র‍্যাব vs র্যাব), which would break matching;
  /// - maps Bangla digits to Western so "২০২৬" finds "2026";
  /// - lowercases (unicode61 folds case too, this keeps LIKE paths consistent).
  static String normalize(String input) {
    final buf = StringBuffer();
    for (final rune in input.runes) {
      if (rune == 0x200C || rune == 0x200D) continue;
      final ch = String.fromCharCode(rune);
      final d = _bnDigits.indexOf(ch);
      buf.write(d == -1 ? ch : '$d');
    }
    return buf.toString().toLowerCase();
  }

  /// Turns free user input into a safe FTS5 MATCH expression:
  /// every token becomes a quoted prefix term, all terms ANDed.
  /// `বিদ্যুৎ বিল 2026` → `"বিদ্যুৎ"* "বিল"* "2026"*`.
  /// Returns null when nothing searchable remains.
  static String? toMatchQuery(String input) {
    final tokens = normalize(
      input,
    ).split(_separator).where((t) => t.isNotEmpty).toList();
    if (tokens.isEmpty) return null;
    return tokens.map((t) => '"$t"*').join(' ');
  }
}
