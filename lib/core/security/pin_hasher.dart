import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// App-lock PIN → salted PBKDF2-HMAC-SHA256, stored as
/// `v1$<iterations>$<salt b64>$<hash b64>` in secure storage.
///
/// A 4–6 digit PIN has at most a million values, so the real protection is
/// the Keystore-backed storage plus the wrong-try waits; the stretching just
/// makes an offline guess costlier. Runs off the UI isolate.
abstract final class PinHasher {
  static const iterations = 20000;
  static const _version = 'v1';

  static final _random = Random.secure();

  /// 4–6 digits.
  static bool isValidPin(String pin) => RegExp(r'^\d{4,6}$').hasMatch(pin);

  static Future<String> hash(String pin, {int rounds = iterations}) {
    final salt = Uint8List.fromList(
      List<int>.generate(16, (_) => _random.nextInt(256)),
    );
    return Isolate.run(() {
      final key = pbkdf2(utf8.encode(pin), salt, rounds);
      return [
        _version,
        '$rounds',
        base64Encode(salt),
        base64Encode(key),
      ].join(r'$');
    });
  }

  static Future<bool> verify(String pin, String stored) async {
    final parts = stored.split(r'$');
    if (parts.length != 4 || parts[0] != _version) return false;
    final rounds = int.tryParse(parts[1]);
    if (rounds == null || rounds <= 0) return false;
    final Uint8List salt, expected;
    try {
      salt = base64Decode(parts[2]);
      expected = base64Decode(parts[3]);
    } on FormatException {
      return false;
    }
    final actual = await Isolate.run(
      () => pbkdf2(utf8.encode(pin), salt, rounds),
    );
    return constantTimeEquals(actual, expected);
  }

  /// PBKDF2 with HMAC-SHA256, one 32-byte block (RFC 8018).
  static Uint8List pbkdf2(List<int> password, List<int> salt, int rounds) {
    final hmac = Hmac(sha256, password);
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final out = Uint8List.fromList(u);
    for (var i = 1; i < rounds; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }

  static bool constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
