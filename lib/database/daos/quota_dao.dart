import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/quota_ledger.dart';

part 'quota_dao.g.dart';

/// Local ledger of AI reads per month (free plan: N per month, N from
/// Remote Config `free_monthly_quota`).
@DriftAccessor(tables: [QuotaLedger])
class QuotaDao extends DatabaseAccessor<AppDatabase> with _$QuotaDaoMixin {
  QuotaDao(super.attachedDatabase);

  /// `yyyy-MM` in local time.
  static String monthKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-'
      '${t.month.toString().padLeft(2, '0')}';

  String get currentMonth => monthKey(attachedDatabase.clock());

  Future<int> usedInMonth(String month) async {
    final c = quotaLedger.id.count();
    final row =
        await (selectOnly(quotaLedger)
              ..addColumns([c])
              ..where(quotaLedger.month.equals(month)))
            .getSingle();
    return row.read(c) ?? 0;
  }

  Future<int> usedThisMonth() => usedInMonth(currentMonth);

  Stream<int> watchUsedThisMonth() {
    final c = quotaLedger.id.count();
    return (selectOnly(quotaLedger)
          ..addColumns([c])
          ..where(quotaLedger.month.equals(currentMonth)))
        .watchSingle()
        .map((r) => r.read(c) ?? 0);
  }

  /// Counts [paperId] against this month. Returns false if it was already
  /// counted (retry / re-read), true if newly consumed.
  Future<bool> consume(String paperId) {
    return transaction(() async {
      final now = attachedDatabase.clock();
      final month = monthKey(now);
      final existing =
          await (select(quotaLedger)..where(
                (q) => q.month.equals(month) & q.paperId.equals(paperId),
              ))
              .getSingleOrNull();
      if (existing != null) return false;
      await into(quotaLedger).insert(
        QuotaLedgerCompanion.insert(
          month: month,
          paperId: paperId,
          usedAt: now,
        ),
      );
      return true;
    });
  }

  /// Whether another paper may be read under [limit] this month.
  Future<bool> hasRemaining(int limit) async => (await usedThisMonth()) < limit;
}
