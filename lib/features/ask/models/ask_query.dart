import '../../../database/enums.dart';

/// What a question asks for.
enum AskIntent {
  /// "ডেসকো বিল কবে দিতে হবে?" / "when does my warranty expire?"
  due,

  /// "গ্যাস বিল কত টাকা?" / "how much is my DESCO bill?"
  amount,

  /// "এই বছর বিদ্যুতে মোট কত খরচ?" / "total spent on bills last month"
  total,

  /// "এই সপ্তাহে কী বাকি?" / "what's due this week?"
  upcoming,

  /// "আমার এনআইডি নম্বর" / "DESCO account number"
  number,

  /// Anything else: show matching papers.
  find,
}

/// A date range `[from, to)` named by the question.
class AskPeriod {
  const AskPeriod({required this.from, required this.to, required this.kind});

  final DateTime from;
  final DateTime to;
  final AskPeriodKind kind;

  bool contains(DateTime d) => !d.isBefore(from) && d.isBefore(to);

  @override
  bool operator ==(Object other) =>
      other is AskPeriod &&
      other.from == from &&
      other.to == to &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(from, to, kind);

  @override
  String toString() => 'AskPeriod($kind, $from → $to)';
}

enum AskPeriodKind {
  today,
  thisWeek,
  thisMonth,
  lastMonth,
  thisYear,
  lastYear,

  /// A named month ("নভেম্বর", "march 2025").
  month,

  /// A bare year ("2025").
  year,
}

/// The parsed question. [terms] are the words left for full-text search
/// (names like "ডেসকো", "samsung"), with synonyms added.
class AskQuery {
  const AskQuery({
    required this.text,
    required this.intent,
    this.type,
    this.terms = const [],
    this.period,
    this.numberHint,
  });

  final String text;
  final AskIntent intent;
  final PaperType? type;
  final List<String> terms;
  final AskPeriod? period;

  /// For [AskIntent.number]: which number ("account", "meter", "nid" …).
  final String? numberHint;

  bool get hasTarget => type != null || terms.isNotEmpty;

  @override
  String toString() =>
      'AskQuery($intent, type: $type, terms: $terms, period: $period, '
      'hint: $numberHint)';
}
