import 'package:drift/drift.dart';

import 'daos/ai_jobs_dao.dart';
import 'daos/papers_dao.dart';
import 'daos/quota_dao.dart';
import 'daos/reminders_dao.dart';
import 'enums.dart';
import 'tables/ai_jobs.dart';
import 'tables/paper_fields.dart';
import 'tables/papers.dart';
import 'tables/quota_ledger.dart';
import 'tables/reminders.dart';

part 'app_database.g.dart';

/// Kagoj's local database (SQLCipher-encrypted on device, see
/// `connection/encrypted_connection.dart`).
///
/// Schema changes: bump [schemaVersion], add a step in [migration], and run
/// `dart run drift_dev make-migrations` to snapshot + test the new schema.
@DriftDatabase(
  tables: [Papers, PaperFields, Reminders, AiJobs, QuotaLedger],
  daos: [PapersDao, RemindersDao, AiJobsDao, QuotaDao],
  include: {'tables/search.drift'},
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;

  /// Injected so tests can control time (backoff, quota months, timestamps).
  final DateTime Function() clock;

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
