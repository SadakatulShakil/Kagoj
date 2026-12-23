import 'package:drift/drift.dart' show Value;

import '../../../database/app_database.dart';
import '../../../database/enums.dart';

/// The reminder sheet's form state. Pure Dart so validation is unit-tested.
///
/// The reminder notifies [leadDays] before [dueDate], at [hour]:[minute].
/// `dueAt` keeps the same clock time so the two stay a whole number of days
/// apart.
class ReminderDraft {
  ReminderDraft({
    this.id,
    this.title = '',
    this.dueDate,
    this.leadDays = 3,
    this.hour = 9,
    this.minute = 0,
    this.repeat = ReminderRepeat.none,
  });

  /// Editing an existing reminder (AI-made ones included).
  factory ReminderDraft.fromReminder(Reminder r) {
    final due = DateTime(r.dueAt.year, r.dueAt.month, r.dueAt.day);
    final at = DateTime(r.remindAt.year, r.remindAt.month, r.remindAt.day);
    final lead = due.difference(at).inHours / 24;
    return ReminderDraft(
      id: r.id,
      title: r.title,
      dueDate: due,
      leadDays: lead.round().clamp(0, 365),
      hour: r.remindAt.hour,
      minute: r.remindAt.minute,
      repeat: r.repeat,
    );
  }

  /// "Remind me" next to a date on the paper.
  factory ReminderDraft.forDate({required String title, DateTime? date}) =>
      ReminderDraft(
        title: title,
        dueDate: date == null
            ? null
            : DateTime(date.year, date.month, date.day),
      );

  /// Choices in the "notify" dropdown (days before the due date).
  static const leadOptions = [0, 1, 3, 7];

  final String? id;
  String title;
  DateTime? dueDate;
  int leadDays;
  int hour;
  int minute;
  ReminderRepeat repeat;

  bool get isNew => id == null;

  /// [leadOptions] plus this draft's value when it is something else.
  List<int> get leadChoices => ({...leadOptions, leadDays}.toList()..sort());

  DateTime? get dueAt {
    final d = dueDate;
    return d == null ? null : DateTime(d.year, d.month, d.day, hour, minute);
  }

  DateTime? get remindAt {
    final d = dueDate;
    return d == null
        ? null
        : DateTime(d.year, d.month, d.day - leadDays, hour, minute);
  }

  /// Translation key of the first problem, or null when it can be saved.
  String? validate(DateTime now) {
    if (title.trim().isEmpty) return 'reminder.err_title';
    final at = remindAt;
    if (at == null) return 'reminder.err_date';
    if (!at.isAfter(now)) return 'reminder.err_past';
    return null;
  }

  /// Row to upsert. Always `source = user`: once edited, an AI re-read must
  /// not replace it. A new date/time re-arms a reminder that was done.
  RemindersCompanion toCompanion(String paperId) => RemindersCompanion(
    id: id == null ? const Value.absent() : Value(id!),
    paperId: Value(paperId),
    title: Value(title.trim()),
    dueAt: Value(dueAt!),
    remindAt: Value(remindAt!),
    repeat: Value(repeat),
    source: const Value(ReminderSource.user),
    isDone: const Value(false),
  );
}
