// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'papers_dao.dart';

// ignore_for_file: type=lint
mixin _$PapersDaoMixin on DatabaseAccessor<AppDatabase> {
  PapersFts get papersFts => attachedDatabase.papersFts;
  $PapersTable get papers => attachedDatabase.papers;
  $PaperFieldsTable get paperFields => attachedDatabase.paperFields;
  $RemindersTable get reminders => attachedDatabase.reminders;
  $AiJobsTable get aiJobs => attachedDatabase.aiJobs;
  PapersDaoManager get managers => PapersDaoManager(this);
}

class PapersDaoManager {
  final _$PapersDaoMixin _db;
  PapersDaoManager(this._db);
  $PapersFtsTableManager get papersFts =>
      $PapersFtsTableManager(_db.attachedDatabase, _db.papersFts);
  $$PapersTableTableManager get papers =>
      $$PapersTableTableManager(_db.attachedDatabase, _db.papers);
  $$PaperFieldsTableTableManager get paperFields =>
      $$PaperFieldsTableTableManager(_db.attachedDatabase, _db.paperFields);
  $$RemindersTableTableManager get reminders =>
      $$RemindersTableTableManager(_db.attachedDatabase, _db.reminders);
  $$AiJobsTableTableManager get aiJobs =>
      $$AiJobsTableTableManager(_db.attachedDatabase, _db.aiJobs);
}
