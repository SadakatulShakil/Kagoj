import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/core/security/pin_hasher.dart';

void main() {
  test('PBKDF2-HMAC-SHA256 matches RFC 7914 test vector', () {
    // RFC 7914 §11: P="passwd", S="salt", c=1, dkLen=64 → first 32 bytes.
    final out = PinHasher.pbkdf2(utf8.encode('passwd'), utf8.encode('salt'), 1);
    expect(
      out.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc',
    );
    // Sanity: one round = HMAC(salt || INT(1)).
    expect(
      out,
      Hmac(
        sha256,
        utf8.encode('passwd'),
      ).convert([...utf8.encode('salt'), 0, 0, 0, 1]).bytes,
    );
  });

  test('hash → verify; wrong PIN, other salt, tampering', () async {
    final a = await PinHasher.hash('2468', rounds: 50);
    final b = await PinHasher.hash('2468', rounds: 50);
    expect(a, isNot(b), reason: 'random salt');
    expect(a.split(r'$'), hasLength(4));
    expect(await PinHasher.verify('2468', a), isTrue);
    expect(await PinHasher.verify('2469', a), isFalse);
    expect(await PinHasher.verify('2468', 'v1\$50\$!!\$!!'), isFalse);
    expect(await PinHasher.verify('2468', 'v9\$50\$aa\$bb'), isFalse);
    expect(await PinHasher.verify('2468', 'garbage'), isFalse);
  });

  test('valid PINs are 4–6 digits', () {
    expect(PinHasher.isValidPin('1234'), isTrue);
    expect(PinHasher.isValidPin('123456'), isTrue);
    expect(PinHasher.isValidPin('123'), isFalse);
    expect(PinHasher.isValidPin('1234567'), isFalse);
    expect(PinHasher.isValidPin('12a4'), isFalse);
    expect(PinHasher.isValidPin('১২৩৪'), isFalse);
  });
}
