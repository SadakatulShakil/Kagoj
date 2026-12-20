import 'package:drift/drift.dart';

import '../enums.dart';
import 'papers.dart';

/// AI reading queue (device-local, not synced). One job per paper.
@DataClassName('AiJob')
@TableIndex(name: 'idx_ai_jobs_runnable', columns: {#status, #nextAttemptAt})
class AiJobs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get paperId =>
      text().unique().references(Papers, #id, onDelete: KeyAction.cascade)();
  TextColumn get status =>
      textEnum<AiStatus>().withDefault(Constant(AiStatus.pending.name))();
  IntColumn get attempts => integer().withDefault(const Constant(0))();

  /// Earliest time the worker may pick this job again (backoff). Null = now.
  DateTimeColumn get nextAttemptAt => dateTime().nullable()();

  /// Machine code of the last failure (e.g. `quota`, `safety`, `invalid_json`).
  TextColumn get lastErrorCode => text().nullable()();
  TextColumn get lastErrorMessage => text().nullable()();
  TextColumn get modelUsed => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}
