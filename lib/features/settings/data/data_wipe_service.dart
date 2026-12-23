import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/error/error_reporter.dart';
import '../../../core/services/file_storage_service.dart';
import '../../../core/services/user_pref_service.dart';
import '../../../database/app_database.dart';

/// "Delete all data". The database is emptied in place (not closed: the
/// whole app holds it) with SQLCipher `secure_delete` on and a `VACUUM`, so
/// the deleted pages are overwritten, not just unlinked. Then paper files,
/// exports, the PIN and preferences.
///
/// Kept on purpose: the Firebase anonymous account (the monthly AI count
/// and Premium live in the Worker against it; deleting it would reset the
/// free quota) and the database key (protects an empty database).
///
/// Every step runs even if an earlier one failed; the first error is
/// rethrown at the end so the UI can say "not everything was deleted".
class DataWipeService {
  DataWipeService({
    required this.db,
    required this.files,
    required this.prefs,
    required this.tempDir,
    this.afterWipe = const [],
  });

  final AppDatabase db;
  final FileStorageService files;
  final UserPrefService prefs;
  final Future<Directory> Function() tempDir;

  /// App services to reset (notifications, lock, premium cache), in order.
  final List<Future<void> Function()> afterWipe;

  Future<void> wipeAll() async {
    Object? firstError;
    StackTrace? firstStack;
    Future<void> step(String name, Future<void> Function() body) async {
      try {
        await body();
      } catch (e, s) {
        ErrorReporter.recordNonFatal(e, s, 'Delete all data: $name');
        firstError ??= e;
        firstStack ??= s;
      }
    }

    await step('database', _wipeDatabase);
    await step('files', () async {
      final dir = Directory(files.absolute(FileStorageService.papersFolder));
      if (await dir.exists()) await dir.delete(recursive: true);
    });
    await step('exports', () async {
      final dir = await tempDir();
      if (await dir.exists()) {
        await for (final e in dir.list()) {
          await e.delete(recursive: true);
        }
      }
    });
    await step('pin', () => prefs.deleteSecure(UserPrefService.lockPinKey));
    await step('prefs', prefs.clearAll);
    for (final (i, hook) in afterWipe.indexed) {
      await step('hook $i', hook);
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError!, firstStack!);
    }
  }

  Future<void> _wipeDatabase() async {
    await db.customStatement('PRAGMA secure_delete = ON');
    await db.transaction(() async {
      // Children first (foreign keys).
      await db.delete(db.paperFields).go();
      await db.delete(db.reminders).go();
      await db.delete(db.aiJobs).go();
      await db.delete(db.quotaLedger).go();
      await db.delete(db.papers).go();
      await db.customStatement('DELETE FROM papers_fts');
    });
    try {
      await db.customStatement('VACUUM');
    } catch (e) {
      // Another connection (background AI work) may hold the file; the
      // rows are gone and secure_delete already zeroed them.
      debugPrint('VACUUM skipped: $e');
    }
  }
}
