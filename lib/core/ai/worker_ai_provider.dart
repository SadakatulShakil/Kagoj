import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../error/app_exception.dart';
import '../error/result.dart';
import '../services/remote_config_service.dart';
import 'ai_client.dart';

/// Gets a Firebase ID token; `forceRefresh` after a 401.
typedef IdTokenProvider = Future<String> Function({bool forceRefresh});

/// [AiClient] backed by the Kagoj Cloudflare Worker (`/worker`).
///
/// Sends the downscaled image(s), the task name and the Firebase ID token to
/// `{ai_proxy_url}/v1/read`. The Worker owns the prompt, schema, model and
/// quota; this class only transports and maps errors (contract:
/// `worker/src/errors.ts`).
class WorkerAiProvider implements AiClient {
  WorkerAiProvider({
    required AiConfig Function() config,
    required IdTokenProvider idToken,
    required bool Function() isOffline,
    String appVersion = '',
    http.Client? client,
  }) : _config = config,
       _idToken = idToken,
       _isOffline = isOffline,
       _appVersion = appVersion,
       _client = client ?? http.Client();

  static const task = 'read_paper';

  final AiConfig Function() _config;
  final IdTokenProvider _idToken;
  final bool Function() _isOffline;
  final String _appVersion;
  final http.Client _client;

  @override
  Future<Result<AiReadResult>> readPaper(AiReadRequest request) =>
      Result.guard(() => _read(request));

  Future<AiReadResult> _read(AiReadRequest request) async {
    final config = _config();
    if (!config.enabled || config.proxyUrl.isEmpty) {
      throw const AiDisabledException();
    }
    if (_isOffline()) throw const OfflineException();
    if (request.images.isEmpty) {
      throw const ValidationException('error.ai_rejected');
    }

    final uri = Uri.parse(config.proxyUrl).resolve('/v1/read');
    final body = jsonEncode({
      'task': task,
      'paperId': request.paperId,
      'locale': request.locale,
      if (_appVersion.isNotEmpty) 'appVersion': _appVersion,
      'images': [
        for (final img in request.images)
          {'mimeType': img.mimeType, 'data': base64Encode(img.bytes)},
      ],
    });
    final timeout = Duration(seconds: config.timeoutSeconds);

    var response = await _post(uri, body, await _idToken(), timeout);
    if (response.statusCode == 401) {
      // Token may have just expired: one forced refresh, then give up.
      response = await _post(
        uri,
        body,
        await _idToken(forceRefresh: true),
        timeout,
      );
    }
    return _handle(response);
  }

  Future<http.Response> _post(
    Uri uri,
    String body,
    String token,
    Duration timeout,
  ) async {
    try {
      return await _client
          .post(
            uri,
            headers: {
              HttpHeaders.authorizationHeader: 'Bearer $token',
              HttpHeaders.contentTypeHeader: 'application/json',
            },
            body: body,
          )
          .timeout(timeout);
    } on TimeoutException catch (e, s) {
      throw NetworkException(cause: e, stackTrace: s);
    } on SocketException catch (e, s) {
      throw NetworkException(cause: e, stackTrace: s);
    } on http.ClientException catch (e, s) {
      throw NetworkException(cause: e, stackTrace: s);
    }
  }

  AiReadResult _handle(http.Response response) {
    if (response.statusCode == 200) {
      try {
        final json = jsonDecode(utf8.decode(response.bodyBytes));
        if (json is! Map<String, dynamic>) {
          throw const FormatException('not an object');
        }
        return AiReadResult.fromJson(json);
      } on FormatException catch (e, s) {
        throw InvalidAiResponseException(cause: e, stackTrace: s);
      } on TypeError catch (e, s) {
        throw InvalidAiResponseException(cause: e, stackTrace: s);
      }
    }
    throw mapError(response.statusCode, response.bodyBytes);
  }

  /// Worker `{error: {code, message, retryAt?}}` → [AppException].
  static AppException mapError(int status, List<int> bodyBytes) {
    String? code;
    String? message;
    DateTime? retryAt;
    try {
      final json = jsonDecode(utf8.decode(bodyBytes));
      final error = json is Map ? json['error'] : null;
      if (error is Map) {
        code = error['code'] as String?;
        message = error['message'] as String?;
        final r = error['retryAt'];
        if (r is String) retryAt = DateTime.tryParse(r)?.toLocal();
      }
    } catch (_) {
      // Not our JSON (e.g. a Cloudflare HTML error page): use the status.
    }
    final cause = 'worker $status ${code ?? '-'}: ${message ?? ''}';
    return switch (code) {
      'unauthenticated' => AuthException(cause: cause),
      'quota_user' => QuotaExceededException(
        isUserQuota: true,
        retryAt: retryAt,
        cause: cause,
      ),
      'quota_service' => QuotaExceededException(retryAt: retryAt, cause: cause),
      'ai_disabled' => AiDisabledException(cause: cause),
      'safety_blocked' => AiSafetyBlockedException(cause: cause),
      'invalid_ai_response' => InvalidAiResponseException(cause: cause),
      // Our request was wrong: retrying the same bytes won't help.
      'bad_request' ||
      'too_large' => const ValidationException('error.ai_rejected'),
      _ => switch (status) {
        401 => AuthException(cause: cause),
        429 => QuotaExceededException(cause: cause),
        _ => NetworkException(cause: cause),
      },
    };
  }
}
