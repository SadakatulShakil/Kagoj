# prefs_auth.md — UserPrefService (prefs + secure tokens + auth)

A singleton combining `SharedPreferences` (non-secret app state) and
`flutter_secure_storage` (tokens). `init()` runs in `main` before `runApp`.
This is the structural spec — implement the methods your app actually uses.

```dart
class UserPrefService {
  UserPrefService._internal();
  static final UserPrefService _instance = UserPrefService._internal();
  factory UserPrefService() => _instance;

  SharedPreferences? _prefs;
  final _secureStorage = const FlutterSecureStorage();

  Future<void> init() async { _prefs ??= await SharedPreferences.getInstance(); }

  // ── App state (SharedPreferences) ──
  String get appLanguage => _prefs?.getString(_kLanguage) ?? 'bn';   // bn-first
  Future<void> setAppLanguage(String code) async => _prefs?.setString(_kLanguage, code);
  bool get hasOnboarded => _prefs?.getBool(_kOnboarded) ?? false;
  Future<void> setOnboarded(bool v) async => _prefs?.setBool(_kOnboarded, v);
  bool get isLoggedIn => _prefs?.getBool(_kLoggedIn) ?? false;
  Future<void> setLoggedIn(bool v) async => _prefs?.setBool(_kLoggedIn, v);

  // ── Tokens (secure storage) + expiry (prefs) ──
  Future<void> saveAccessToken(String t) => _secureStorage.write(key: _keyAccessToken, value: t);
  Future<String?> getAccessToken() => _secureStorage.read(key: _keyAccessToken);
  Future<void> saveRefreshToken(String t) => _secureStorage.write(key: _keyRefreshToken, value: t);
  Future<String?> getRefreshToken() => _secureStorage.read(key: _keyRefreshToken);
  Future<void> saveAccessTokenExpiry(DateTime e) async => _prefs?.setString(_kExpiry, e.toIso8601String());
  DateTime? get accessTokenExpiry { final s = _prefs?.getString(_kExpiry); return s == null ? null : DateTime.tryParse(s); }

  // ── FCM ──
  String? get fcmToken => _prefs?.getString(_keyFcmToken);
  Future<void> saveFireBaseData(String token) async => _prefs?.setString(_keyFcmToken, token);
  String? get lastSyncedFcmToken => _prefs?.getString(_kLastSyncedFcmToken);
  Future<void> setLastSyncedFcmToken(String t) async => _prefs?.setString(_kLastSyncedFcmToken, t);
  Future<void> clearLastSyncedFcmToken() async => _prefs?.remove(_kLastSyncedFcmToken);

  // ── Cached models (optional, for offline-first) ──
  // cachedUser / setCachedUser, cachedProfessions, cachedCurrentWeather, etc.
  // Store as jsonEncode(model.toJson()); read with model.fromJson(jsonDecode(...)).

  // ── Profile update (also the FCM-token sync channel) ──
  Future<UserModel?> updateProfile({
    String? name, int? professionId, String? preferredLanguage, String? fcmToken,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (professionId != null) body['professionId'] = professionId;
    if (preferredLanguage != null) body['preferredLanguage'] = preferredLanguage;
    if (fcmToken != null) body['fcmToken'] = fcmToken;
    final resp = await ApiClient().put(ApiEndpoints.userMeUrl, body: body);
    final data = resp is Map ? resp['data'] : null;
    if (data is Map<String, dynamic>) {
      final user = UserModel.fromJson(data);
      await setCachedUser(user);
      if (fcmToken != null) await setLastSyncedFcmToken(fcmToken);
      return user;
    }
    return null;
  }

  Future<void> clearSession() async {
    await _secureStorage.delete(key: _keyAccessToken);
    await _secureStorage.delete(key: _keyRefreshToken);
    await setLoggedIn(false);
    // keep onboarding + language; clear cached user + tokens + last-synced fcm.
  }

  // ── Saved locations / GPS (see references/location.md) ──
  bool get isFollowingGPS => _prefs?.getBool(_keyFollowGPS) ?? true;
  Future<void> setFollowGPS(bool v) async => _prefs?.setBool(_keyFollowGPS, v);
  String? get lat => _prefs?.getString(_keyLat);
  String? get lon => _prefs?.getString(_keyLon);
  Future<SavedLocation?> fetchLocationDetailsFromApi({required double lat, required double lon}) async { /* reverse-geocode via your API */ }
  Future<void> upsertGpsLocation(SavedLocation gps, {bool makeCurrent = false}) async { /* persist GPS entry */ }
}
```

Auth flow pieces that live elsewhere (wire them to this service):
- **OTP login**: `AuthController.submitLogin` → POST `loginUrl {phone}` → OTP page →
  `verifyOtp {phone, otp, purpose}` → on success save tokens + `setLoggedIn(true)`
  → sync FCM token (see notifications) → LocationGate → Home.
- **BD phone normalize** (if used): accept `+8801…/8801…/01…/1…` → canonical
  `01XXXXXXXXX`, validate `^01[3-9]\d{8}$`.
- **Logout**: `clearSession()` + `FcmSyncService().deleteToken()` (user-initiated
  only, not on forced session-expiry).
