import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

/// Opens the SQLCipher-encrypted database at [file] on a background isolate.
///
/// [hexKey] is a 64-char hex string used as a *raw* key (`x'…'`), which skips
/// SQLCipher's PBKDF2 derivation — fast open, same strength since the key is
/// already 256 random bits.
QueryExecutor openEncryptedExecutor(File file, String hexKey) {
  return NativeDatabase.createInBackground(
    file,
    isolateSetup: setupSqlCipher,
    setup: (db) => applyCipherKey(db, hexKey),
  );
}

/// Must run on every isolate that touches sqlite (drift's isolate included):
/// on Android the `sqlite3` package would otherwise load plain libsqlite3.
void setupSqlCipher() {
  open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
}

/// Verifies SQLCipher is really loaded, applies the key, and proves the key
/// is correct. Throws [StateError] otherwise — never silently writes a
/// plaintext database.
void applyCipherKey(Database db, String hexKey) {
  if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(hexKey)) {
    throw StateError('Invalid database key format');
  }
  final cipher = db.select('PRAGMA cipher_version;');
  if (cipher.isEmpty || (cipher.first.values.first?.toString() ?? '').isEmpty) {
    throw StateError(
      'SQLCipher is not available — refusing to open an unencrypted database',
    );
  }
  db.execute("PRAGMA key = \"x'$hexKey'\";");
  // Fails with "file is not a database" if the key is wrong.
  db.select('SELECT count(*) FROM sqlite_master;');
  db.execute('PRAGMA journal_mode = WAL;');
  // The UI isolate and the WorkManager isolate (AI queue) each hold a
  // connection: wait for the other's write lock instead of failing.
  db.execute('PRAGMA busy_timeout = 5000;');
}
