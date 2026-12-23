import 'package:flutter/material.dart' show DateUtils;

import '../../../database/daos/reminders_dao.dart';
import '../../../database/enums.dart';
import '../data/reminder_scheduler.dart';

/// Groups of the upcoming list. Label key: `reminder.section_<name>`.
enum AgendaSection {
  overdue,
  today,
  week,
  later;

  String get labelKey => 'reminder.section_$name';
}

/// One row of the upcoming list: the reminder, its paper, and the due date
/// that matters now (a repeating reminder's next one).
class AgendaItem {
  const AgendaItem({required this.row, required this.due});

  final ReminderWithPaper row;
  final DateTime due;
}

typedef AgendaGroup = ({AgendaSection section, List<AgendaItem> items});

class Agenda {
  Agenda._();

  /// Due date to show/sort by: the stored one, or for repeating reminders
  /// the next occurrence from today on (they're never "overdue").
  static DateTime effectiveDue(ReminderWithPaper row, DateTime now) {
    final r = row.reminder;
    if (r.repeat == ReminderRepeat.none) return r.dueAt;
    final startOfToday = DateUtils.dateOnly(now);
    return ReminderScheduler.nextFire(
          r.dueAt,
          r.repeat,
          startOfToday.subtract(const Duration(milliseconds: 1)),
        ) ??
        r.dueAt;
  }

  static AgendaSection sectionOf(DateTime due, DateTime now) {
    final today = DateUtils.dateOnly(now);
    final day = DateUtils.dateOnly(due);
    if (day.isBefore(today)) return AgendaSection.overdue;
    if (day == today) return AgendaSection.today;
    if (day.isBefore(today.add(const Duration(days: 8)))) {
      return AgendaSection.week;
    }
    return AgendaSection.later;
  }

  /// Non-empty groups in section order, each soonest first.
  static List<AgendaGroup> group(List<ReminderWithPaper> rows, DateTime now) {
    final items = [
      for (final row in rows) AgendaItem(row: row, due: effectiveDue(row, now)),
    ]..sort((a, b) => a.due.compareTo(b.due));
    return [
      for (final s in AgendaSection.values)
        if (items.where((i) => sectionOf(i.due, now) == s).toList()
            case final list when list.isNotEmpty)
          (section: s, items: list),
    ];
  }
}
