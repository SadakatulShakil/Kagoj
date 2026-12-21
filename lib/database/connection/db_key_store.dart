import 'dart:math';

import '../../core/services/user_pref_service.dart';

/// The 256-bit SQLCipher key, generated once per install and kept in
/// flutter_secure_storage (Android Keystore / iOS Keychain).
class DbKeyStore {
  DbKeyStore({UserPrefService? prefs}) : _prefs = prefs ?? UserPrefService();

  static const _keyName = 'kagoj_db_key_v1';
  final UserPrefService _prefs;

  /// Returns the existing key, or creates one. [created] tells the caller a
  /// brand-new key was generated — if a database file already exists at that
  /// point it was encrypted with a lost key and cannot be opened.
  Future<({String hexKey, bool created})> obtain() async {
    final existing = await _prefs.readSecure(_keyName);
    if (existing != null && existing.length == 64) {
      return (hexKey: existing, created: false);
    }
    final key = generateHexKey();
    await _prefs.writeSecure(_keyName, key);
    return (hexKey: key, created: true);
  }

  /// The existing key, or null. Never creates one (background isolates).
  Future<String?> read() async {
    final existing = await _prefs.readSecure(_keyName);
    return existing != null && existing.length == 64 ? existing : null;
  }

  /// Used by "delete all data".
  Future<void> destroy() => _prefs.deleteSecure(_keyName);

  static String generateHexKey([Random? random]) {
    final rng = random ?? Random.secure();
    final buf = StringBuffer();
    for (var i = 0; i < 32; i++) {
      buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buf.toString();
  }
}
