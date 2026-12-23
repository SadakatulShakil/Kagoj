import 'dart:async';

import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/ai/ai_client.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/error/error_reporter.dart';
import '../../../../core/network/network_controller.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/services/user_pref_service.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../database/app_database.dart';
import '../../../../database/db_service.dart';
import '../../../../routes/app_routes.dart';
import '../../data/ask_context_builder.dart';
import '../../data/ask_query_parser.dart';
import '../../data/local_answerer.dart';
import '../../models/ask_answer.dart';
import '../../models/ask_message.dart';

/// The Ask screen: every question is answered from the phone first; only
/// when that fails may the user send it to the AI ([askAi]), after agreeing
/// once to what is sent ([needsConsent] / [giveConsent]).
class AskController extends GetxController {
  AskController({
    Future<AppDatabase> Function()? database,
    AiClient? client,
    bool Function()? isOffline,
    String Function()? language,
    AiConfig Function()? config,
    bool Function()? hasConsent,
    Future<void> Function()? saveConsent,
    DateTime Function()? clock,
  }) : _database = database ?? (() async => (await DbService.ready).db),
       _client =
           client ??
           (Get.isRegistered<AiClient>() ? Get.find<AiClient>() : null),
       _isOffline =
           isOffline ??
           (() =>
               Get.isRegistered<NetworkController>() &&
               Get.find<NetworkController>().isOffline),
       _language = language ?? (() => Get.locale?.languageCode ?? 'bn'),
       _config = config ?? (() => RemoteConfigService().ai),
       _hasConsent = hasConsent ?? (() => UserPrefService().askAiConsent),
       _saveConsent =
           saveConsent ?? (() => UserPrefService().setAskAiConsent(true)),
       _clock = clock ?? DateTime.now;

  final Future<AppDatabase> Function() _database;
  final AiClient? _client;
  final bool Function() _isOffline;
  final String Function() _language;
  final AiConfig Function() _config;
  final bool Function() _hasConsent;
  final Future<void> Function() _saveConsent;
  final DateTime Function() _clock;

  static const _uuid = Uuid();

  final messages = <AskMessage>[].obs;

  /// A question is being answered (locally or by the AI).
  final busy = false.obs;

  /// Suggestion chips on the empty screen (translation keys).
  static const suggestionKeys = [
    'ask.suggest_due',
    'ask.suggest_week',
    'ask.suggest_total',
    'ask.suggest_nid',
    'ask.suggest_warranty',
  ];

  /// "Ask AI" can be offered at all (configured and switched on).
  bool get aiAvailable {
    final c = _config();
    return _client != null &&
        c.enabled &&
        c.askAiEnabled &&
        c.proxyUrl.isNotEmpty;
  }

  bool get isOffline => _isOffline();
  int get freeMonthlyAsks => _config().freeMonthlyAsks;
  bool get needsConsent => !_hasConsent();
  Future<void> giveConsent() => _saveConsent();

  /// Answers [text] from local data; a miss becomes a "not found" bubble
  /// with the AI offer.
  Future<void> ask(String text) async {
    final question = text.trim();
    if (question.isEmpty || busy.value) return;
    busy.value = true;
    try {
      messages.add(
        AskMessage(
          id: _uuid.v4(),
          state: AskMessageState.question,
          text: question,
        ),
      );
      final query = AskQueryParser(clock: _clock).parse(question);
      AskAnswer? answer;
      try {
        final db = await _database();
        answer = await LocalAnswerer(
          db: db,
          lang: _language(),
          clock: _clock,
        ).answer(query);
      } catch (e, s) {
        ErrorReporter.recordNonFatal(e, s, 'Ask local answer');
      }
      messages.add(
        AskMessage(
          id: _uuid.v4(),
          state: answer == null
              ? AskMessageState.notFound
              : AskMessageState.answered,
          query: query,
          answer: answer,
        ),
      );
    } finally {
      busy.value = false;
    }
  }

  /// Sends the question of reply [messageId] (a "not found" or failed
  /// bubble) to the AI. The page asks for consent first.
  Future<void> askAi(String messageId) async {
    final i = messages.indexWhere((m) => m.id == messageId);
    final client = _client;
    if (i < 0 || busy.value || client == null) return;
    final msg = messages[i];
    final query = msg.query;
    if (query == null) return;

    void set(AskMessage m) {
      final j = messages.indexWhere((x) => x.id == messageId);
      if (j >= 0) messages[j] = m;
    }

    if (_isOffline()) {
      set(
        msg.copyWith(
          state: AskMessageState.error,
          errorKey: 'ask.err_offline',
          canRetry: true,
        ),
      );
      return;
    }
    busy.value = true;
    set(msg.copyWith(state: AskMessageState.thinking));
    try {
      final db = await _database();
      final papers = await AskContextBuilder(
        db: db,
        clock: _clock,
      ).build(query);
      final result = await client.askPapers(
        AiAskRequest(
          requestId: msg.id,
          question: query.text,
          locale: _language(),
          papers: papers,
        ),
      );
      switch (result.errorOrNull) {
        case final AppException e:
          set(_failed(msg, e));
        case null:
          final r = result.getOrThrow();
          final sources = <Paper>[
            for (final id in r.paperIds)
              if (await db.papersDao.getPaper(id) case final p?
                  when !p.isDeleted)
                p,
          ];
          set(
            msg.copyWith(
              state: AskMessageState.answered,
              answer: AskAnswer(
                text: r.answer,
                papers: sources,
                source: AskSource.ai,
                found: r.found,
              ),
            ),
          );
      }
    } catch (e, s) {
      ErrorReporter.recordNonFatal(e, s, 'Ask AI');
      set(
        msg.copyWith(
          state: AskMessageState.error,
          errorKey: 'ask.err_failed',
          canRetry: true,
        ),
      );
    } finally {
      busy.value = false;
    }
  }

  AskMessage _failed(AskMessage msg, AppException e) {
    final (key, retry, params) = switch (e) {
      OfflineException() => ('ask.err_offline', true, const <String, String>{}),
      QuotaExceededException(isUserQuota: true, :final retryAt) => (
        retryAt == null ? 'ask.err_quota' : 'ask.err_quota_until',
        false,
        {
          if (retryAt != null)
            'date': BanglaNumber.date(retryAt, lang: _language()),
        },
      ),
      QuotaExceededException() => (
        'ask.err_busy',
        true,
        const <String, String>{},
      ),
      AiDisabledException() => (
        'ask.err_ai_off',
        false,
        const <String, String>{},
      ),
      AiSafetyBlockedException() => (
        'ask.err_safety',
        false,
        const <String, String>{},
      ),
      _ => ('ask.err_failed', true, const <String, String>{}),
    };
    return msg.copyWith(
      state: AskMessageState.error,
      errorKey: key,
      errorParams: params,
      canRetry: retry,
    );
  }

  void openPaper(String paperId) =>
      Get.toNamed<void>(AppRoutes.paperFor(paperId));

  void clear() => messages.clear();
}
