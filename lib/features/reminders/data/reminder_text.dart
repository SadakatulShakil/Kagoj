import '../../../core/localization/app_translations.dart';
import '../../../core/utils/bangla_number.dart';
import '../../../database/app_database.dart';
import '../../../database/enums.dart';

/// Notification title/body for a reminder, in [lang], without GetX (works
/// in the WorkManager isolate). `initializeDateFormatting` must have run.
class ReminderText {
  const ReminderText(this.lang);

  final String lang;

  String _t(String key, [Map<String, String> p = const {}]) =>
      AppTranslations.text(lang, key, p);

  /// The paper's title, else its type's name, else null.
  String? paperName(Paper? paper) {
    if (paper == null) return null;
    if (paper.title.trim().isNotEmpty) return paper.title.trim();
    if (paper.type != PaperType.other) return _t(paper.type.labelKey);
    return null;
  }

  String title(Reminder r, Paper? paper) {
    final t = r.title.trim();
    if (t.isNotEmpty) return t;
    return paperName(paper) ?? _t('reminder.notif_default_title');
  }

  /// "শেষ তারিখ ২৮ ডিসেম্বর ২০২৬ · DESCO bill". Repeating reminders say how
  /// often instead of a date (the stored due date is only the first one).
  String body(Reminder r, Paper? paper) {
    final when = switch (r.repeat) {
      ReminderRepeat.none => _t('reminder.due_on', {
        'date': BanglaNumber.date(r.dueAt, lang: lang),
      }),
      ReminderRepeat.monthly => _t('reminder.repeat_monthly'),
      ReminderRepeat.yearly => _t('reminder.repeat_yearly'),
    };
    final name = paperName(paper);
    return name == null || name == title(r, paper) ? when : '$when · $name';
  }
}
