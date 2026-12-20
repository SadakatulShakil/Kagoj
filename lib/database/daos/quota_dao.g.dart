// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'quota_dao.dart';

// ignore_for_file: type=lint
mixin _$QuotaDaoMixin on DatabaseAccessor<AppDatabase> {
  $QuotaLedgerTable get quotaLedger => attachedDatabase.quotaLedger;
  QuotaDaoManager get managers => QuotaDaoManager(this);
}

class QuotaDaoManager {
  final _$QuotaDaoMixin _db;
  QuotaDaoManager(this._db);
  $$QuotaLedgerTableTableManager get quotaLedger =>
      $$QuotaLedgerTableTableManager(_db.attachedDatabase, _db.quotaLedger);
}
