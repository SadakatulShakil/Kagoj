import 'package:flutter_test/flutter_test.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/database/daos/reminders_dao.dart';
import 'package:kagoj/database/enums.dart';
import 'package:kagoj/features/reminders/models/agenda.dart';

void main() {
  final now = DateTime(2026, 12, 20, 15);

  ReminderWithPaper row(
    String id,
    DateTime due, {
    ReminderRepeat repeat = ReminderRepeat.none,
  }) => (
    reminder: Reminder(
      id: id,
      title: id,
      dueAt: due,
      remindAt: due,
      repeat: repeat,
      notificationId: id.hashCode & 0x7fffffff,
      isDone: false,
      source: ReminderSource.user,
      isDeleted: false,
      createdAt: now,
      updatedAt: now,
    ),
    paper: null,
  );

  test('sections by due day: overdue, today, next 7 days, later', () {
    final groups = Agenda.group([
      row('later', DateTime(2027, 2, 1)),
      row('today-am', DateTime(2026, 12, 20, 9)), // Earlier today: still today.
      row('overdue', DateTime(2026, 12, 19, 23)),
      row('week-end', DateTime(2026, 12, 27, 9)),
      row('just-later', DateTime(2026, 12, 28, 9)),
      row('tomorrow', DateTime(2026, 12, 21, 9)),
    ], now);

    expect(groups.map((g) => g.section), AgendaSection.values);
    Map<AgendaSection, List<String>> ids() => {
      for (final g in groups)
        g.section: [for (final i in g.items) i.row.reminder.id],
    };
    expect(ids(), {
      AgendaSection.overdue: ['overdue'],
      AgendaSection.today: ['today-am'],
      AgendaSection.week: ['tomorrow', 'week-end'],
      AgendaSection.later: ['just-later', 'later'],
    });
  });

  test('repeating reminders show their next due date, never overdue', () {
    final groups = Agenda.group([
      row('rent', DateTime(2026, 3, 5, 9), repeat: ReminderRepeat.monthly),
      row('tax', DateTime(2025, 12, 20, 9), repeat: ReminderRepeat.yearly),
    ], now);
    final byId = {
      for (final g in groups)
        for (final i in g.items) i.row.reminder.id: (g.section, i.due),
    };
    expect(byId['rent'], (AgendaSection.later, DateTime(2027, 1, 5, 9)));
    expect(byId['tax'], (
      AgendaSection.today,
      DateTime(2026, 12, 20, 9),
    ), reason: 'today counts even if the hour has passed');
  });

  test('empty in, empty out', () {
    expect(Agenda.group(const [], now), isEmpty);
  });
}
