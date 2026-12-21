import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';

import '../core/error/app_exception.dart';
import '../core/error/error_reporter.dart';
import 'app_database.dart';
import 'connection/db_key_store.dart';
import 'connection/encrypted_connection.dart';

/// Owns the single [AppDatabase]. Opened in `main`'s deferred init; screens
/// `await DbService.ready` before their first query.
class DbService extends GetxService {
  DbService(this.db);

  static const fileName = 'kagoj.db';

  final AppDatabase db;

  static Completer<DbService> _ready = Completer<DbService>();

  /// Completes with the service, or with a [DatabaseException] if opening failed.
  static Future<DbService> get ready => _ready.future;

  static AppDatabase get database => Get.find<DbService>().db;

  /// Opens the encrypted database and registers the service. Idempotent
  /// while opening or once open; after a *failed* open, calling again retries.
  static Future<DbService> init({DbKeyStore? keyStore}) {
    if (_failed) {
      _ready = Completer<DbService>();
      _failed = false;
    }
    if (_ready.isCompleted || _opening) return _ready.future;
    _opening = true;
    unawaited(_open(keyStore ?? DbKeyStore()));
    return _ready.future;
  }

  static bool _opening = false;
  static bool _failed = false;

  static Future<void> _open(DbKeyStore keyStore) async {
    try {
      final db = await openDatabase(keyStore: keyStore);
      final service = Get.put(DbService(db), permanent: true);
      _ready.complete(service);
    } catch (e, s) {
      final error = DatabaseException(cause: e, stackTrace: s);
      ErrorReporter.recordNonFatal(e, s, 'DbService.open');
      // Already reported; listeners still receive the error, but an
      // un-awaited failure must not surface again as a fatal zone error.
      _ready.future.ignore();
      _failed = true;
      _ready.completeError(error, s);
    } finally {
      _opening = false;
    }
  }

  /// Opens the encrypted database without registering it. Used by [init]
  /// and by the WorkManager isolate (AI queue), which has no GetX app.
  ///
  /// [allowNewKey] false (background work): if the key can't be read, throw
  /// instead of creating a new one — a transient Keystore failure must never
  /// move the user's database aside.
  static Future<AppDatabase> openDatabase({
    DbKeyStore? keyStore,
    bool allowNewKey = true,
  }) async {
    await applyWorkaroundToOpenSqlCipherOnOldAndroidVersions();
    setupSqlCipher();

    // Application support (not documents): not user-visible, not in iOS
    // Files app. Android auto-backup is disabled in the manifest because the
    // Keystore-bound key cannot be restored with it.
    final dir = await getApplicationSupportDirectory();
    final file = File(p.join(dir.path, fileName));

    final store = keyStore ?? DbKeyStore();
    final ({String hexKey, bool created}) key;
    if (allowNewKey) {
      key = await store.obtain();
    } else {
      final existing = await store.read();
      if (existing == null || !await file.exists()) {
        throw StateError('Database key or file not available');
      }
      key = (hexKey: existing, created: false);
    }
    if (key.created && await file.exists()) {
      // DB from a previous install/backup whose key is gone: unreadable.
      // Keep it aside (don't delete user bytes) and start fresh.
      final aside =
          '${file.path}.unreadable-${DateTime.now().millisecondsSinceEpoch}';
      await file.rename(aside);
      ErrorReporter.recordNonFatal(
        StateError('DB key missing; moved old DB to $aside'),
      );
    }

    final db = AppDatabase(openEncryptedExecutor(file, key.hexKey));
    // Force the open now so key/cipher errors surface here, not on the
    // first query.
    await db.customSelect('SELECT 1').get();
    return db;
  }

  /// Test hook: register an in-memory database.
  @visibleForTesting
  static DbService registerForTest(AppDatabase db) {
    _ready = Completer<DbService>();
    final service = Get.put(DbService(db), permanent: true);
    _ready.complete(service);
    return service;
  }

  @override
  void onClose() {
    unawaited(db.close());
    super.onClose();
  }
}
