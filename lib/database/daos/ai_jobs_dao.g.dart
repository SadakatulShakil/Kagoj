// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_jobs_dao.dart';

// ignore_for_file: type=lint
mixin _$AiJobsDaoMixin on DatabaseAccessor<AppDatabase> {
  $PapersTable get papers => attachedDatabase.papers;
  $AiJobsTable get aiJobs => attachedDatabase.aiJobs;
  AiJobsDaoManager get managers => AiJobsDaoManager(this);
}

class AiJobsDaoManager {
  final _$AiJobsDaoMixin _db;
  AiJobsDaoManager(this._db);
  $$PapersTableTableManager get papers =>
      $$PapersTableTableManager(_db.attachedDatabase, _db.papers);
  $$AiJobsTableTableManager get aiJobs =>
      $$AiJobsTableTableManager(_db.attachedDatabase, _db.aiJobs);
}
