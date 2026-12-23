import '../../../database/app_database.dart';

/// A paper with its fields and reminders, as the paper screen shows it.
class PaperDetail {
  const PaperDetail({
    required this.paper,
    required this.fields,
    this.reminders = const [],
  });

  final Paper paper;
  final List<PaperField> fields;

  /// Not deleted (done ones included, shown ticked).
  final List<Reminder> reminders;
}
