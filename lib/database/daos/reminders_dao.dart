import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../tables/reminders.dart';

part 'reminders_dao.g.dart';

@DriftAccessor(tables: [Reminders])
class RemindersDao extends DatabaseAccessor<AppDatabase>
    with _$RemindersDaoMixin {
  RemindersDao(super.attachedDatabase);

  static const _uuid = Uuid();

  DateTime get _now => attachedDatabase.clock();

  Expression<bool> _active($RemindersTable r) =>
      r.isDeleted.equals(false) & r.isDone.equals(false);

  /// Not-done reminders whose notify time is at/after [from] (default now),
  /// soonest first.
  Stream<List<Reminder>> watchUpcoming({DateTime? from}) {
    final since = from ?? _now;
    return (select(reminders)
          ..where((r) => _active(r) & r.remindAt.isBiggerOrEqualValue(since))
          ..orderBy([(r) => OrderingTerm.asc(r.remindAt)]))
        .watch();
  }

  /// Reminders of one paper (paper detail screen).
  Stream<List<Reminder>> watchForPaper(String paperId) {
    return (select(reminders)
          ..where((r) => r.paperId.equals(paperId) & r.isDeleted.equals(false))
          ..orderBy([(r) => OrderingTerm.asc(r.remindAt)]))
        .watch();
  }

  /// Every active reminder — used to reschedule notifications after reboot
  /// or restore (phase 8).
  Future<List<Reminder>> allActive() =>
      (select(reminders)
            ..where(_active)
            ..orderBy([(r) => OrderingTerm.asc(r.remindAt)]))
          .get();

  Future<Reminder?> getById(String id) =>
      (select(reminders)..where((r) => r.id.equals(id))).getSingleOrNull();

  /// Inserts (new id + notification id allocated) or updates by id.
  /// Returns the stored row so the caller can (re)schedule its notification.
  Future<Reminder> upsert(RemindersCompanion reminder) {
    return transaction(() async {
      final now = _now;
      final existing = reminder.id.present
          ? await getById(reminder.id.value)
          : null;
      if (existing != null) {
        await (update(reminders)..where((r) => r.id.equals(existing.id))).write(
          reminder.copyWith(
            id: const Value.absent(),
            notificationId: const Value.absent(),
            createdAt: const Value.absent(),
            updatedAt: Value(now),
          ),
        );
        return (await getById(existing.id))!;
      }
      final id = reminder.id.present ? reminder.id.value : _uuid.v4();
      await into(reminders).insert(
        reminder.copyWith(
          id: Value(id),
          notificationId: Value(await _nextNotificationId()),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      return (await getById(id))!;
    });
  }

  Future<void> markDone(String id, {bool done = true}) =>
      (update(reminders)..where((r) => r.id.equals(id))).write(
        RemindersCompanion(isDone: Value(done), updatedAt: Value(_now)),
      );

  Future<void> softDelete(String id) =>
      (update(reminders)..where((r) => r.id.equals(id))).write(
        RemindersCompanion(
          isDeleted: const Value(true),
          updatedAt: Value(_now),
        ),
      );

  /// Smallest unused positive id above the current max (fits in int32).
  Future<int> _nextNotificationId() async {
    final maxExpr = reminders.notificationId.max();
    final row = await (selectOnly(
      reminders,
    )..addColumns([maxExpr])).getSingle();
    final next = (row.read(maxExpr) ?? 0) + 1;
    // Practically unreachable; wrap rather than overflow the 32-bit int.
    return next > 0x7FFFFFFF ? 1 : next;
  }
}
