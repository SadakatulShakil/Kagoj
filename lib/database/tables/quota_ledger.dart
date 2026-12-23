import 'package:drift/drift.dart';

/// One row per paper successfully AI-read in a month. Unique (month, paper)
/// so retries and re-reads never double-count. Local, for display only: the
/// real monthly limit is the Worker's D1 `quota_usage` (see `/v1/premium/status`).
@DataClassName('QuotaEntry')
class QuotaLedger extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `yyyy-MM` in device local time, e.g. `2026-12`.
  TextColumn get month => text().withLength(min: 7, max: 7)();

  /// Not a foreign key on purpose: deleting a paper must not refund quota.
  TextColumn get paperId => text()();
  DateTimeColumn get usedAt => dateTime()();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {month, paperId},
  ];
}
