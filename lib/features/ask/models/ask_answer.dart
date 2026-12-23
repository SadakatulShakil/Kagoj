import '../../../database/app_database.dart';

enum AskSource { local, ai }

/// An answer, already in the user's language: a headline, optional detail
/// lines, and the papers it came from (tappable).
class AskAnswer {
  const AskAnswer({
    required this.text,
    required this.source,
    this.lines = const [],
    this.papers = const [],
    this.found = true,
  });

  final String text;
  final List<String> lines;
  final List<Paper> papers;
  final AskSource source;

  /// False when the AI said the papers don't contain the answer.
  final bool found;
}
