# api_client.md — ApiClient, ApiEndpoints, NetworkController

A singleton HTTP client with: `Accept-Language` on every call, offline guard,
one-shot shared refresh-token on 401, 403 "account deactivated" handling, and
off-isolate JSON decode for big payloads. Replace `your_app` + the LoginPage import.

## `core/network/api_client.dart`
```dart
import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:get/get.dart';
import '../../features/auth/.../login_page.dart';   // TODO path
import '../services/user_pref_service.dart';
import 'api_endpoints.dart';
import 'network_controller.dart';
import 'network_exceptions.dart';

class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();

  final http.Client _client = http.Client();
  final Duration _timeout = const Duration(seconds: 8);

  Future<String?>? _refreshFuture;   // shared across concurrent 401s
  bool _loggingOut = false;          // guard: N concurrent 401s → one logout
  bool _showingInactiveDialog = false;

  bool get _isOffline =>
      Get.isRegistered<NetworkController>() && Get.find<NetworkController>().isOffline;

  Map<String, String> _getHeaders({Map<String, String>? extraHeaders}) {
    final lang = Get.locale?.languageCode ?? 'bn';
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Accept-Language': lang,
    };
    if (extraHeaders != null) headers.addAll(extraHeaders);
    return headers;
  }

  Future<dynamic> get(String url, {Map<String, String>? headers}) => _send('GET', url, headers: headers);
  Future<dynamic> post(String url, {dynamic body, Map<String, String>? headers}) => _send('POST', url, body: body, headers: headers);
  Future<dynamic> put(String url, {dynamic body, Map<String, String>? headers}) => _send('PUT', url, body: body, headers: headers);
  Future<dynamic> delete(String url, {dynamic body, Map<String, String>? headers}) => _send('DELETE', url, body: body, headers: headers);

  Future<dynamic> _send(String method, String url,
      {dynamic body, Map<String, String>? headers, bool isRetry = false}) async {
    try {
      if (_isOffline) throw 'error.no_internet'.tr;
      final uri = Uri.parse(url);
      final finalHeaders = _getHeaders(extraHeaders: headers);
      final response = switch (method) {
        'GET' => await _client.get(uri, headers: finalHeaders).timeout(_timeout),
        'PUT' => await _client.put(uri, headers: finalHeaders, body: body == null ? null : jsonEncode(body)).timeout(_timeout),
        'DELETE' => await _client.delete(uri, headers: finalHeaders, body: body == null ? null : jsonEncode(body)).timeout(_timeout),
        _ => await _client.post(uri, headers: finalHeaders, body: body == null ? null : jsonEncode(body)).timeout(_timeout),
      };

      // 401 ONLY for authenticated requests (carried Authorization). A 401 on a
      // public endpoint (login/signup) is a normal error, not session-expiry.
      if (response.statusCode == 401 && finalHeaders.containsKey('Authorization')) {
        if (!isRetry) {
          final newToken = await _refreshAccessToken();
          if (newToken != null) {
            final retry = Map<String, String>.from(headers ?? {})..['Authorization'] = 'Bearer $newToken';
            return _send(method, url, body: body, headers: retry, isRetry: true);
          }
        }
        await _forceLogout();
      }
      if (response.statusCode == 403 && finalHeaders.containsKey('Authorization')) {
        await _handleAccountInactive();
      }
      return await _processResponse(response);
    } catch (e) {
      log('🔴 [API] ERROR $url: $e');
      throw NetworkExceptions.getErrorMessage(e);
    }
  }

  // Add putMultipart(...) for file uploads (mirror _send's 401 handling) — see
  // UserPrefService.uploadProfilePicture call site.

  Future<String?> _refreshAccessToken() =>
      _refreshFuture ??= _performRefresh().whenComplete(() => _refreshFuture = null);

  Future<String?> _performRefresh() async {
    final refreshToken = await UserPrefService().getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) return null;
    try {
      final resp = await post(ApiEndpoints.refreshTokenUrl, body: {'refreshToken': refreshToken});
      final data = resp is Map ? resp['data'] : null;
      final newAccess = data is Map ? data['accessToken']?.toString() : null;
      if (newAccess == null || newAccess.isEmpty) return null;
      await UserPrefService().saveAccessToken(newAccess);
      final exp = data is Map ? data['accessTokenExpiresIn'] : null;
      if (exp is int) await UserPrefService().saveAccessTokenExpiry(DateTime.now().add(Duration(seconds: exp)));
      final newRefresh = data is Map ? data['refreshToken']?.toString() : null;
      if (newRefresh != null && newRefresh.isNotEmpty) await UserPrefService().saveRefreshToken(newRefresh);
      return newAccess;
    } catch (_) { return null; }
  }

  Future<void> _forceLogout({bool announce = true}) async {
    if (_loggingOut) return;
    _loggingOut = true;
    try {
      await UserPrefService().clearSession();
      Get.offAll(() => const LoginPage());
      if (announce) Get.snackbar('common.error'.tr, 'error.session_expired'.tr);
    } finally { _loggingOut = false; }
  }

  Future<void> _handleAccountInactive() async {
    if (_showingInactiveDialog || _loggingOut) return;
    _showingInactiveDialog = true;
    try {
      await Get.dialog(
        PopScope(canPop: false, child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
          title: Text('error.account_inactive_title'.tr),
          content: Text('error.account_inactive_message'.tr),
          actions: [ElevatedButton(onPressed: () => Get.back(), child: Text('common.ok'.tr))],
        )),
        barrierDismissible: false,
      );
      await _forceLogout(announce: false);
    } finally { _showingInactiveDialog = false; }
  }

  /// Call (unawaited) on app start/resume — refreshes if near expiry so most
  /// requests never hit the reactive 401 path.
  Future<void> ensureValidToken() async {
    final token = await UserPrefService().getAccessToken();
    if (token == null || token.isEmpty) return;
    final expiry = UserPrefService().accessTokenExpiry;
    if (expiry == null) return;
    if (DateTime.now().isBefore(expiry.subtract(const Duration(minutes: 10)))) return;
    await _refreshAccessToken();
  }

  // Big payloads decode off the main isolate so jsonDecode can't drop frames.
  Future<dynamic> _decodeJson(String body) =>
      body.length > 50 * 1024 ? compute(jsonDecode, body) : Future.value(jsonDecode(body));

  Future<dynamic> _processResponse(http.Response response) async {
    final body = response.body.trim();
    if (body.startsWith('<')) throw Exception('Server returned HTML instead of JSON');
    if (body.isEmpty) throw Exception('Empty response body');
    if (response.statusCode >= 200 && response.statusCode < 300) return await _decodeJson(body);
    try {
      final decoded = await _decodeJson(body);
      final msg = decoded is Map ? (decoded['message'] ?? decoded['error'])?.toString() : null;
      throw (msg != null && msg.isNotEmpty) ? msg
          : 'error.request_failed'.trParams({'code': '${response.statusCode}'});
    } on FormatException {
      throw 'error.request_failed'.trParams({'code': '${response.statusCode}'});
    }
  }
}
```

## `core/network/api_endpoints.dart` (skeleton)
```dart
class ApiEndpoints {
  ApiEndpoints._();
  static const String baseUrlUser = 'https://<host>/api/v1';   // TODO
  // Android emulator → http://10.0.2.2:<port>/...   physical device → http://<LAN-IP>:<port>/...
  // Android http needs usesCleartextTraffic (dev). macOS LAN IP: `ipconfig getifaddr en0`.

  static const String loginUrl        = '$baseUrlUser/users/login';
  static const String verifyOtpUrl    = '$baseUrlUser/users/verify-otp';
  static const String signupUrl       = '$baseUrlUser/users/signup';
  static const String refreshTokenUrl = '$baseUrlUser/users/refresh-token';
  static const String userMeUrl       = '$baseUrlUser/users/me';   // profile update (PUT) incl fcmToken
  static const String logoutUrl       = '$baseUrlUser/users/logout';
  // + feature endpoints as needed.

  static const String checkNetwork = 'https://clients3.google.com/generate_204';
}
```

## `core/network/network_controller.dart`
A GetxController using `connectivity_plus` exposing `bool isOffline`. Put it in
`main` (`Get.put(NetworkController())`). ApiClient reads it to fail fast when
offline. `network_exceptions.dart` maps errors (timeout, socket, String) to a
user-facing message; it passes Strings (server messages / `.tr` keys) through
untouched so `_processResponse` thrown messages reach snackbars verbatim.
