import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/database/connection/db_key_store.dart';
import 'package:kagoj/database/search_text.dart';

void main() {
  group('SearchText', () {
    test('normalize maps Bangla digits, drops ZWJ/ZWNJ, lowercases', () {
      expect(SearchText.normalize('বিল ২০২৬'), 'বিল 2026');
      expect(SearchText.normalize('র\u200D্যাব\u200C'), 'র্যাব');
      expect(SearchText.normalize('DESCO'), 'desco');
    });

    test('toMatchQuery quotes tokens as ANDed prefix terms', () {
      expect(SearchText.toMatchQuery('বিদ্যুৎ বিল'), '"বিদ্যুৎ"* "বিল"*');
      expect(SearchText.toMatchQuery('INV-2026'), '"inv"* "2026"*');
    });

    test('toMatchQuery strips FTS syntax and returns null for nothing', () {
      expect(SearchText.toMatchQuery('"a" OR (b*)'), '"a"* "or"* "b"*');
      expect(SearchText.toMatchQuery('  '), isNull);
      expect(SearchText.toMatchQuery('*"()'), isNull);
    });
  });

  group('DbKeyStore', () {
    test('generates 64 lowercase hex chars (256-bit)', () {
      final key = DbKeyStore.generateHexKey(Random(1));
      expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(DbKeyStore.generateHexKey(), isNot(DbKeyStore.generateHexKey()));
    });
  });
}
