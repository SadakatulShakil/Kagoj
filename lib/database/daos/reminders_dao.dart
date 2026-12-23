import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../enums.dart';
import '../tables/papers.dart';
import '../tables/reminders.dart';

part 'reminders_dao.g.dart';

/// An active reminder with its paper (null for a reminder without one).
typedef ReminderWithPaper = ({Reminder reminder, Paper? paper});

@DriftAccessor(tables: [Reminders, Papers])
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

  /// Every active reminder (incl. ones whose paper is deleted — see
  /// [activeWithPapers] for what is notified).
  Future<List<Reminder>> allActive() =>
      (select(reminders)
            ..where(_active)
            ..orderBy([(r) => OrderingTerm.asc(r.remindAt)]))
          .get();

  /// Not done, not deleted, and its paper (if any) not deleted — what gets
  /// notifications and what the upcoming list shows. Soonest due first.
  JoinedSelectStatement<HasResultSet, dynamic> _activeWithPapers() {
    final q =
        select(reminders).join([
            leftOuterJoin(papers, papers.id.equalsExp(reminders.paperId)),
          ])
          ..where(
            _active(reminders) &
                (papers.id.isNull() | papers.isDeleted.equals(false)),
          )
          ..orderBy([
            OrderingTerm.asc(reminders.dueAt),
            OrderingTerm.asc(reminders.remindAt),
            OrderingTerm.asc(reminders.id),
          ]);
    return q;
  }

  ReminderWithPaper _row(TypedResult r) =>
      (reminder: r.readTable(reminders), paper: r.readTableOrNull(papers));

  Future<List<ReminderWithPaper>> activeWithPapers() async =>
      (await _activeWithPapers().get()).map(_row).toList();

  /// Re-emits when reminders or papers change (titles, deletes).
  Stream<List<ReminderWithPaper>> watchActiveWithPapers() =>
      _activeWithPapers().watch().map((rows) => rows.map(_row).toList());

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

  /// How long before a deadline an AI reminder notifies, and at what hour.
  static const aiLeadTime = Duration(days: 3);
  static const aiNotifyHour = 9;

  /// Replaces the AI-made reminders of [paperId] (re-reads must not
  /// duplicate them). Earlier AI reminders that aren't done are tombstoned;
  /// user reminders are never touched. Dates in the past are skipped.
  /// `remindAt` = [aiLeadTime] before the due date at [aiNotifyHour]:00, but
  /// never earlier than an hour from now. Returns the stored rows (phase 8
  /// schedules their notifications).
  Future<List<Reminder>> replaceAiReminders(
    String paperId,
    List<({String title, DateTime dueDate, ReminderRepeat repeat})> items,
  ) {
    return transaction(() async {
      final now = _now;
      await (update(reminders)..where(
            (r) =>
                r.paperId.equals(paperId) &
                r.source.equalsValue(ReminderSource.ai) &
                r.isDone.equals(false) &
                r.isDeleted.equals(false),
          ))
          .write(
            RemindersCompanion(
              isDeleted: const Value(true),
              updatedAt: Value(now),
            ),
          );
      final today = DateTime(now.year, now.month, now.day);
      final stored = <Reminder>[];
      for (final item in items) {
        final due = DateTime(
          item.dueDate.year,
          item.dueDate.month,
          item.dueDate.day,
          aiNotifyHour,
        );
        if (due.isBefore(today)) continue;
        final preferred = due.subtract(aiLeadTime);
        final earliest = now.add(const Duration(hours: 1));
        stored.add(
          await upsert(
            RemindersCompanion(
              paperId: Value(paperId),
              title: Value(item.title),
              dueAt: Value(due),
              remindAt: Value(
                preferred.isBefore(earliest) ? earliest : preferred,
              ),
              repeat: Value(item.repeat),
              source: const Value(ReminderSource.ai),
            ),
          ),
        );
      }
      return stored;
    });
  }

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
