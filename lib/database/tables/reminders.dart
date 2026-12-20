import 'package:drift/drift.dart';

import '../enums.dart';
import 'papers.dart';

/// Local-notification reminders. Synced (UUID id, tombstones).
///
/// [notificationId] is device-local (flutter_local_notifications needs a
/// 32-bit int); it is allocated on insert and re-allocated after a restore.
@DataClassName('Reminder')
@TableIndex(
  name: 'idx_reminders_due',
  columns: {#isDeleted, #isDone, #remindAt},
)
class Reminders extends Table {
  TextColumn get id => text()();
  TextColumn get paperId =>
      text().nullable().references(Papers, #id, onDelete: KeyAction.cascade)();
  TextColumn get title => text()();

  /// The real deadline (e.g. bill due date).
  DateTimeColumn get dueAt => dateTime()();

  /// When to notify (usually some days before [dueAt]).
  DateTimeColumn get remindAt => dateTime()();
  TextColumn get repeat => textEnum<ReminderRepeat>().withDefault(
    Constant(ReminderRepeat.none.name),
  )();
  IntColumn get notificationId => integer().unique()();
  BoolColumn get isDone => boolean().withDefault(const Constant(false))();
  TextColumn get source => textEnum<ReminderSource>().withDefault(
    Constant(ReminderSource.user.name),
  )();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
