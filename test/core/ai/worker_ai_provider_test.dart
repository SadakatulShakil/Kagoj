import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kagoj/core/ai/ai_client.dart';
import 'package:kagoj/core/ai/worker_ai_provider.dart';
import 'package:kagoj/core/error/app_exception.dart';
import 'package:kagoj/core/premium/premium_api.dart';
import 'package:kagoj/core/services/remote_config_service.dart';
import 'package:kagoj/database/enums.dart';

const _config = AiConfig(proxyUrl: 'https://ai.example.dev');

final _request = AiReadRequest(
  paperId: 'paper-1',
  images: [
    AiImage(bytes: Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3])),
  ],
  locale: 'bn',
);

Map<String, Object?> _okBody() => {
  'result': {
    'paper_type': 'bill',
    'title': 'ডেসকো বিল',
    'summary': 'বিদ্যুৎ বিল',
    'language': 'bn',
    'fields': [
      {
        'key': 'due_date',
        'label': 'শেষ তারিখ',
        'value': '2026-12-28',
        'value_type': 'date',
        'confidence': 0.9,
      },
      {'key': 'broken'}, // skipped
    ],
    'reminders': [
      {'title': 'বিল দিন', 'date': '2026-12-28', 'repeat': 'monthly'},
    ],
  },
  'model': '@cf/google/gemma-4-26b-a4b-it',
  'provider': 'workers-ai',
  'promptVersion': 'read_paper.v1',
  'quota': {'month': '2026-12', 'used': 3, 'limit': 20, 'premium': false},
};

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response _error(int status, String code, {String? retryAt}) =>
    _json(status, {
      'error': {
        'code': code,
        'message': code,
        if (retryAt != null) 'retryAt': retryAt,
      },
    });

WorkerAiProvider _provider(
  MockClientHandler handler, {
  AiConfig config = _config,
  bool offline = false,
  List<bool>? refreshes,
}) => WorkerAiProvider(
  config: () => config,
  idToken: ({bool forceRefresh = false}) async {
    refreshes?.add(forceRefresh);
    return forceRefresh ? 'fresh-token' : 'cached-token';
  },
  isOffline: () => offline,
  client: MockClient(handler),
);

Future<AppException> _failure(WorkerAiProvider p) async =>
    (await p.readPaper(_request)).errorOrNull!;

void main() {
  _askTests();
  _premiumTests();

  test(
    'POSTs task, paper, base64 image and bearer token; parses result',
    () async {
      late http.Request sent;
      final p = _provider((req) async {
        sent = req;
        return _json(200, _okBody());
      });

      final r = (await p.readPaper(_request)).getOrThrow();

      expect(sent.url.toString(), 'https://ai.example.dev/v1/read');
      expect(sent.headers['authorization'], 'Bearer cached-token');
      final body = jsonDecode(sent.body) as Map<String, dynamic>;
      expect(body['task'], 'read_paper');
      expect(
        body.containsKey('prompt'),
        isFalse,
        reason: 'Worker owns the prompt',
      );
      expect(body['paperId'], 'paper-1');
      expect(
        base64Decode((body['images'] as List).first['data'] as String),
        _request.images.first.bytes,
      );

      expect(r.paperType, PaperType.bill);
      expect(r.fields, hasLength(1));
      expect(r.fields.first.valueType, FieldValueType.date);
      expect(r.reminders.single.repeat, ReminderRepeat.monthly);
      expect(r.reminders.single.date, DateTime(2026, 12, 28));
      expect(r.model, '@cf/google/gemma-4-26b-a4b-it');
      expect(r.quota?.used, 3);
    },
  );

  test('401 → refreshes the token once and retries', () async {
    final refreshes = <bool>[];
    var calls = 0;
    final p = _provider((req) async {
      calls++;
      return req.headers['authorization'] == 'Bearer fresh-token'
          ? _json(200, _okBody())
          : _error(401, 'unauthenticated');
    }, refreshes: refreshes);

    expect((await p.readPaper(_request)).isSuccess, isTrue);
    expect(calls, 2);
    expect(refreshes, [false, true]);
  });

  test('401 twice → AuthException', () async {
    final p = _provider((_) async => _error(401, 'unauthenticated'));
    expect(await _failure(p), isA<AuthException>());
  });

  test('quota_user → user quota with retryAt (keeps paper waiting)', () async {
    final p = _provider(
      (_) async =>
          _error(429, 'quota_user', retryAt: '2026-12-31T18:00:00.000Z'),
    );
    final e = await _failure(p) as QuotaExceededException;
    expect(e.isUserQuota, isTrue);
    expect(e.retryAt, DateTime.utc(2026, 12, 31, 18).toLocal());
    expect(e.isRetryable, isTrue);
  });

  test('quota_service (daily neuron limit) → service quota', () async {
    final p = _provider(
      (_) async =>
          _error(503, 'quota_service', retryAt: '2026-12-22T00:00:00.000Z'),
    );
    final e = await _failure(p) as QuotaExceededException;
    expect(e.isUserQuota, isFalse);
    expect(e.retryAt, isNotNull);
  });

  test('maps the remaining codes', () async {
    final cases = <String, Matcher>{
      'ai_disabled': isA<AiDisabledException>(),
      'safety_blocked': isA<AiSafetyBlockedException>(),
      'invalid_ai_response': isA<InvalidAiResponseException>(),
      'bad_request': isA<ValidationException>(),
      'too_large': isA<ValidationException>(),
      'upstream_error': isA<NetworkException>(),
      'internal': isA<NetworkException>(),
    };
    for (final MapEntry(:key, :value) in cases.entries) {
      final p = _provider((_) async => _error(500, key));
      expect(await _failure(p), value, reason: key);
    }
  });

  test('non-JSON error page falls back to HTTP status', () async {
    final p = _provider((_) async => http.Response('<html>502</html>', 502));
    expect(await _failure(p), isA<NetworkException>());
    final q = _provider((_) async => http.Response('rate limited', 429));
    expect(await _failure(q), isA<QuotaExceededException>());
  });

  test('200 with a broken body → InvalidAiResponseException', () async {
    final p = _provider((_) async => http.Response('{"result": 5}', 200));
    expect(await _failure(p), isA<InvalidAiResponseException>());
    final q = _provider((_) async => http.Response('not json', 200));
    expect(await _failure(q), isA<InvalidAiResponseException>());
  });

  test('socket error → NetworkException', () async {
    final p = _provider((_) async => throw const SocketException('reset'));
    expect(await _failure(p), isA<NetworkException>());
  });

  test('offline / kill switch / missing URL never touch the network', () async {
    var calls = 0;
    Future<http.Response> handler(http.Request _) async {
      calls++;
      return _json(200, _okBody());
    }

    expect(
      await _failure(_provider(handler, offline: true)),
      isA<OfflineException>(),
    );
    expect(
      await _failure(
        _provider(
          handler,
          config: const AiConfig(enabled: false, proxyUrl: 'https://x.dev'),
        ),
      ),
      isA<AiDisabledException>(),
    );
    expect(
      await _failure(_provider(handler, config: const AiConfig())),
      isA<AiDisabledException>(),
    );
    expect(calls, 0);
  });
}

void _askTests() {
  const ask = AiAskRequest(
    requestId: 'msg-1',
    question: 'ডেসকো বিল কবে?',
    locale: 'bn',
    papers: [
      AiAskPaper(
        id: 'p1',
        type: PaperType.bill,
        title: 'ডেসকো বিল',
        date: '2026-11-30',
        fields: [
          AiAskField(
            label: 'শেষ তারিখ',
            value: '2026-12-28',
            valueType: FieldValueType.date,
          ),
        ],
      ),
    ],
  );

  group('askPapers', () {
    test('POSTs text only to /v1/ask and parses the answer', () async {
      late http.Request sent;
      final p = _provider((req) async {
        sent = req;
        return _json(200, {
          'result': {
            'answer': '২৮ ডিসেম্বর',
            'found': true,
            'paper_ids': ['p1', 7],
          },
          'quota': {'month': '2026-12', 'used': 4, 'limit': 30},
        });
      });
      final r = (await p.askPapers(ask)).getOrThrow();
      expect(sent.url.toString(), 'https://ai.example.dev/v1/ask');
      expect(
        sent.headers[HttpHeaders.authorizationHeader],
        'Bearer cached-token',
      );
      final body = jsonDecode(sent.body) as Map<String, dynamic>;
      expect(
        body.keys,
        containsAll(['task', 'requestId', 'question', 'papers']),
      );
      expect(body['task'], 'ask');
      expect(body.containsKey('images'), isFalse);
      expect((body['papers'] as List).single, {
        'id': 'p1',
        'type': 'bill',
        'title': 'ডেসকো বিল',
        'date': '2026-11-30',
        'fields': [
          {'label': 'শেষ তারিখ', 'value': '2026-12-28', 'valueType': 'date'},
        ],
      });
      expect(r.answer, '২৮ ডিসেম্বর');
      expect(r.paperIds, ['p1']);
      expect(r.quota?.limit, 30);
    });

    test('quota_user → user quota exception with retryAt', () async {
      final p = _provider(
        (_) async => _error(429, 'quota_user', retryAt: '2026-12-31T18:00:00Z'),
      );
      final e = (await p.askPapers(ask)).errorOrNull;
      expect(e, isA<QuotaExceededException>());
      expect((e! as QuotaExceededException).isUserQuota, isTrue);
    });

    test('switched off by ask_ai_enabled or offline: no request', () async {
      var calls = 0;
      Future<http.Response> handler(http.Request _) async {
        calls++;
        return _json(200, {});
      }

      final off = _provider(
        handler,
        config: const AiConfig(proxyUrl: 'https://x.dev', askAiEnabled: false),
      );
      expect(
        (await off.askPapers(ask)).errorOrNull,
        isA<AiDisabledException>(),
      );
      final offline = _provider(handler, offline: true);
      expect(
        (await offline.askPapers(ask)).errorOrNull,
        isA<OfflineException>(),
      );
      expect(calls, 0);
    });

    test('a 200 without an answer is an invalid AI response', () async {
      final p = _provider((_) async => _json(200, {'result': {}}));
      expect(
        (await p.askPapers(ask)).errorOrNull,
        isA<InvalidAiResponseException>(),
      );
    });
  });
}

void _premiumTests() {
  group('premium transport', () {
    test('works while AI is switched off; status is a GET', () async {
      final seen = <String>[];
      final api = WorkerPremiumApi(
        _provider(
          (req) async {
            seen.add('${req.method} ${req.url.path}');
            if (req.url.path == '/v1/premium/verify') {
              expect(jsonDecode(req.body), {
                'platform': 'android',
                'productId': 'kagoj_premium_yearly',
                'purchaseToken': 'tok',
              });
            }
            return _json(200, {
              'premium': true,
              'premiumUntil': '2027-12-20T00:00:00.000Z',
              'productId': 'kagoj_premium_yearly',
              'reads': {'used': 1, 'limit': 300},
            });
          },
          config: const AiConfig(
            proxyUrl: 'https://ai.example.dev',
            enabled: false,
          ),
        ),
      );
      final v = await api.verify(
        productId: 'kagoj_premium_yearly',
        purchaseToken: 'tok',
      );
      expect(v.premium, isTrue);
      final s = await api.status();
      expect(s.reads?.limit, 300);
      expect(seen, ['POST /v1/premium/verify', 'GET /v1/premium/status']);
    });

    test('purchase_invalid → PurchaseInvalidException', () async {
      final api = WorkerPremiumApi(
        _provider((_) async => _error(402, 'purchase_invalid')),
      );
      await expectLater(
        api.verify(productId: 'kagoj_premium_monthly', purchaseToken: 'x'),
        throwsA(isA<PurchaseInvalidException>()),
      );
    });

    test('offline is still offline', () async {
      final api = WorkerPremiumApi(
        _provider((_) async => _json(200, {}), offline: true),
      );
      await expectLater(api.status(), throwsA(isA<OfflineException>()));
    });
  });
}
