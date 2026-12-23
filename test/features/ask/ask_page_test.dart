import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kagoj/app.dart';
import 'package:kagoj/core/ai/ai_client.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/error/result.dart';
import 'package:kagoj/core/localization/app_translations.dart';
import 'package:kagoj/core/services/remote_config_service.dart';
import 'package:kagoj/core/theme/app_theme.dart';
import 'package:kagoj/database/app_database.dart';
import 'package:kagoj/features/ask/domen/controllers/ask_controller.dart';
import 'package:kagoj/features/ask/models/ask_message.dart';
import 'package:kagoj/features/ask/presentation/pages/ask_page.dart';

import '../../database/test_db.dart';
import 'ask_fixture.dart';

const bn = AppTranslations.bnStrings;
const en = AppTranslations.enStrings;

class _FakeAi implements AiClient {
  _FakeAi(this.reply);
  Result<AiAskResult> Function(AiAskRequest) reply;
  final requests = <AiAskRequest>[];

  @override
  Future<Result<AiAskResult>> askPapers(AiAskRequest request) async {
    requests.add(request);
    return reply(request);
  }

  @override
  Future<Result<AiReadResult>> readPaper(AiReadRequest request) =>
      throw UnimplementedError();
}

void main() {
  late TestClock clock;
  late AppDatabase db;
  late AskFixture f;
  late _FakeAi ai;
  late bool consent;
  late bool offline;

  setUpAll(() async {
    await initializeDateFormatting('bn');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    clock = TestClock(DateTime(2026, 12, 20, 10));
    db = openTestDb(clock);
    ai = _FakeAi(
      (r) => Result.success(
        AiAskResult(
          answer: 'AI says: check the DESCO bill.',
          found: true,
          paperIds: [r.papers.first.id],
        ),
      ),
    );
    consent = false;
    offline = false;
  });

  tearDown(() async {
    Get.reset();
    Get.locale = null;
    await db.close();
  });

  Future<void> drain(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<AskController> pump(
    WidgetTester tester, {
    Size size = const Size(360, 740),
    Locale locale = const Locale('bn'),
    AiConfig config = const AiConfig(proxyUrl: 'https://ai.example.dev'),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    f = (await tester.runAsync(() => seedPapers(db)))!;
    final c = Get.put(
      AskController(
        database: () async => db,
        client: ai,
        isOffline: () => offline,
        language: () => locale.languageCode,
        config: () => config,
        hasConsent: () => consent,
        saveConsent: () async => consent = true,
        clock: () => clock.now,
      ),
    );
    await tester.pumpWidget(
      Builder(
        builder: (context) => ScreenUtilInit(
          designSize: KagojApp.designSizeFor(MediaQuery.sizeOf(context)),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: locale,
            theme: AppTheme.light,
            home: const AskPage(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(const Key('ask_input')), text);
    await tester.tap(find.byKey(const Key('ask_send')));
    await drain(tester);
  }

  testWidgets('360dp Bangla: suggestions answer locally, offline-safe', (
    tester,
  ) async {
    offline = true; // Local answers never need the network.
    await pump(tester);
    expect(find.byKey(const Key('ask_intro')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const Key('ask.suggest_week')));
    await drain(tester);
    expect(find.text(bn['ask.suggest_week']!), findsOneWidget); // Question.
    expect(find.text('আগামী ৭ দিনে ১টি রিমাইন্ডার'), findsOneWidget);
    expect(find.byKey(const Key('ask_badge_local')), findsOneWidget);
    expect(find.byKey(Key('ask_source_${f.gas}')), findsOneWidget);
    expect(ai.requests, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('not found → consent once → AI answer with sources', (
    tester,
  ) async {
    final c = await pump(tester, locale: const Locale('en'));
    await send(tester, 'Which bill was the most expensive?');
    expect(find.byKey(const Key('ask_not_found')), findsOneWidget);
    expect(find.byKey(const Key('ask_ai')), findsOneWidget);

    // Cancel the consent sheet: nothing is sent.
    await tester.tap(find.byKey(const Key('ask_ai')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ask_consent_sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ask_consent_cancel')));
    await tester.pumpAndSettle();
    expect(ai.requests, isEmpty);
    expect(consent, isFalse);

    await tester.tap(find.byKey(const Key('ask_ai')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ask_consent_ok')));
    await drain(tester);
    expect(consent, isTrue);
    expect(ai.requests, hasLength(1));
    final sent = ai.requests.single;
    expect(sent.question, 'Which bill was the most expensive?');
    expect(sent.locale, 'en');
    expect(sent.papers.map((p) => p.type.name), everyElement('bill'));
    // The reply bubble's id is the requestId (a retry is counted once).
    expect(c.messages.last.id, sent.requestId);

    expect(find.text('AI says: check the DESCO bill.'), findsOneWidget);
    expect(find.byKey(const Key('ask_badge_ai')), findsOneWidget);
    expect(
      find.byKey(Key('ask_source_${sent.papers.first.id}')),
      findsOneWidget,
    );

    // Consent is remembered: the next AI question goes straight out.
    await send(tester, 'Which bill was the cheapest?');
    await tester.tap(find.byKey(const Key('ask_ai')));
    await drain(tester);
    expect(find.byKey(const Key('ask_consent_sheet')), findsNothing);
    expect(ai.requests, hasLength(2));
  });

  testWidgets('quota used → message without retry; network → retry', (
    tester,
  ) async {
    consent = true;
    ai.reply = (_) => Result.failure(
      QuotaExceededException(isUserQuota: true, retryAt: DateTime(2027, 1, 1)),
    );
    final c = await pump(tester, locale: const Locale('en'));
    await send(tester, 'Which bill was the most expensive?');
    await tester.tap(find.byKey(const Key('ask_ai')));
    await drain(tester);
    expect(
      find.text(
        en['ask.err_quota_until']!.replaceAll('@date', '1 January 2027'),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('ask_retry')), findsNothing);

    ai.reply = (_) => const Result.failure(NetworkException());
    await send(tester, 'Which bill is oldest?');
    await tester.tap(find.byKey(const Key('ask_ai')));
    await drain(tester);
    expect(find.text(en['ask.err_failed']!), findsOneWidget);
    expect(find.byKey(const Key('ask_retry')), findsOneWidget);

    ai.reply = (r) => const Result.success(
      AiAskResult(answer: 'Now it works.', found: true, paperIds: []),
    );
    final id = c.messages.last.id;
    await tester.tap(find.byKey(const Key('ask_retry')));
    await drain(tester);
    expect(find.text('Now it works.'), findsOneWidget);
    expect(ai.requests.last.requestId, id);
    expect(c.messages.last.state, AskMessageState.answered);
  });

  testWidgets('offline: Ask AI disabled with a note; AI off: no button', (
    tester,
  ) async {
    offline = true;
    await pump(tester, locale: const Locale('en'));
    await send(tester, 'Which bill was the most expensive?');
    final button = tester.widget<ButtonStyleButton>(
      find.byKey(const Key('ask_ai')),
    );
    expect(button.onPressed, isNull);
    expect(find.text(en['ask.ai_offline']!), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    Get.reset();

    offline = false;
    await pump(
      tester,
      locale: const Locale('en'),
      config: const AiConfig(proxyUrl: 'https://x.dev', askAiEnabled: false),
    );
    await send(tester, 'Which bill was the most expensive?');
    expect(find.byKey(const Key('ask_not_found')), findsOneWidget);
    expect(find.byKey(const Key('ask_ai')), findsNothing);
  });

  testWidgets('1024dp: width-capped, no overflow; clear empties the chat', (
    tester,
  ) async {
    await pump(tester, size: const Size(1024, 800), locale: const Locale('en'));
    await send(tester, 'When is my DESCO bill due?');
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(find.byKey(const Key('ask_list'))).width,
      lessThanOrEqualTo(720),
    );
    await tester.tap(find.byKey(const Key('ask_clear')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('ask_intro')), findsOneWidget);
  });
}
