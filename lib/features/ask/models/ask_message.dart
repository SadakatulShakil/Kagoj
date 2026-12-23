import 'ask_answer.dart';
import 'ask_query.dart';

enum AskMessageState {
  /// The user's question.
  question,

  /// An answer (local or AI).
  answered,

  /// Local data couldn't answer: offer "Ask AI".
  notFound,

  /// Waiting for the AI.
  thinking,

  /// The AI call failed ([AskMessage.errorKey]).
  error,
}

/// One bubble of the Ask screen (kept for this session only).
class AskMessage {
  const AskMessage({
    required this.id,
    required this.state,
    this.text = '',
    this.query,
    this.answer,
    this.errorKey,
    this.errorParams = const {},
    this.canRetry = false,
  });

  /// Also the Worker `requestId` of this message's AI question, so a retry
  /// is counted once.
  final String id;
  final AskMessageState state;

  /// The question text (for [AskMessageState.question]).
  final String text;

  /// The question this reply belongs to.
  final AskQuery? query;
  final AskAnswer? answer;
  final String? errorKey;
  final Map<String, String> errorParams;
  final bool canRetry;

  bool get isMine => state == AskMessageState.question;

  AskMessage copyWith({
    AskMessageState? state,
    AskAnswer? answer,
    String? errorKey,
    Map<String, String>? errorParams,
    bool? canRetry,
  }) => AskMessage(
    id: id,
    state: state ?? this.state,
    text: text,
    query: query,
    answer: answer ?? this.answer,
    errorKey: errorKey,
    errorParams: errorParams ?? const {},
    canRetry: canRetry ?? false,
  );
}
