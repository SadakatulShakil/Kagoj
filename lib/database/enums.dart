/// Enums persisted by name (drift `textEnum`). NEVER rename a value —
/// that breaks existing rows. Add new values at the end.
library;

/// Kind of paper. Label key: `paper_type.<name>`.
enum PaperType {
  bill,
  ticket,
  nid,
  warranty,
  receipt,
  schoolNotice,
  deed,
  prescription,
  other;

  String get labelKey => 'paper_type.$name';

  static PaperType parse(String? value) => PaperType.values.firstWhere(
    (t) => t.name == value,
    orElse: () => PaperType.other,
  );
}

/// AI reading lifecycle, mirrored on both `papers.ai_status` and
/// `ai_jobs.status`. `pending → processing → done | failed | waitingQuota`.
/// Label key: `ai_status.<name>`.
enum AiStatus {
  /// No AI job (manual entry, or AI disabled at capture time).
  none,
  pending,
  processing,
  done,
  failed,

  /// Monthly free quota used up — processed on the 1st or after upgrade.
  waitingQuota;

  String get labelKey => 'ai_status.$name';
}

/// How a field value should be displayed / edited.
/// Label key: `value_type.<name>`.
enum FieldValueType {
  text,
  date,
  amount,
  phone,
  idNumber,
  number,
  address;

  String get labelKey => 'value_type.$name';
}

enum ReminderRepeat { none, monthly, yearly }

enum ReminderSource { ai, user }
