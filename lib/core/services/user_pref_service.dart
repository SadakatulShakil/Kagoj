import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// App preferences (SharedPreferences) + secrets (flutter_secure_storage).
///
/// [init] must complete in `main` before `runApp`. Getters are synchronous
/// after that. No auth tokens live here: Kagoj uses Firebase Anonymous auth,
/// whose session the Firebase SDK persists itself.
class UserPrefService {
  UserPrefService._internal();
  static final UserPrefService _instance = UserPrefService._internal();
  factory UserPrefService() => _instance;

  static const _kLanguage = 'app_language';
  static const _kOnboarded = 'has_onboarded';
  static const _kThemeMode = 'theme_mode';
  static const _kNotifRationaleShown = 'notification_rationale_shown';
  static const _kVaultLayout = 'vault_layout';
  static const _kAskAiConsent = 'ask_ai_consent';
  static const _kPremiumUntil = 'premium_until';
  static const _kPremiumProduct = 'premium_product';
  static const _kPremiumVerifyPending = 'premium_verify_pending';
  static const _kQuotaSheetMonth = 'quota_sheet_month';

  SharedPreferences? _prefs;
  FlutterSecureStorage _secure = const FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  /// Test hook: inject a fake secure storage.
  @visibleForTesting
  set secureStorage(FlutterSecureStorage storage) => _secure = storage;

  @visibleForTesting
  void resetForTest() => _prefs = null;

  SharedPreferences get _p {
    final p = _prefs;
    if (p == null) throw StateError('UserPrefService.init() was not awaited');
    return p;
  }

  // ── Language (bn-first) ──────────────────────────────────────────────────
  String get appLanguage => _p.getString(_kLanguage) ?? 'bn';
  Future<void> setAppLanguage(String code) => _p.setString(_kLanguage, code);

  // ── Onboarding ───────────────────────────────────────────────────────────
  bool get hasOnboarded => _p.getBool(_kOnboarded) ?? false;
  Future<void> setOnboarded(bool value) => _p.setBool(_kOnboarded, value);

  bool get notificationRationaleShown =>
      _p.getBool(_kNotifRationaleShown) ?? false;
  Future<void> setNotificationRationaleShown(bool value) =>
      _p.setBool(_kNotifRationaleShown, value);

  // ── Theme ────────────────────────────────────────────────────────────────
  ThemeMode get themeMode => switch (_p.getString(_kThemeMode)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  Future<void> setThemeMode(ThemeMode mode) =>
      _p.setString(_kThemeMode, mode.name);

  // ── Vault ────────────────────────────────────────────────────────────────
  /// Saved grid/list choice (`VaultLayout.name`), null until first toggle.
  String? get vaultLayout => _p.getString(_kVaultLayout);
  Future<void> setVaultLayout(String name) => _p.setString(_kVaultLayout, name);

  // ── Ask ──────────────────────────────────────────────────────────────────
  /// The user saw what "Ask AI" sends and agreed (asked once).
  bool get askAiConsent => _p.getBool(_kAskAiConsent) ?? false;
  Future<void> setAskAiConsent(bool value) => _p.setBool(_kAskAiConsent, value);

  // ── Premium ──────────────────────────────────────────────────────────────
  /// Last known premium end (cache; the Worker decides). Null = free.
  DateTime? get premiumUntil {
    final v = _p.getString(_kPremiumUntil);
    return v == null ? null : DateTime.tryParse(v);
  }

  String? get premiumProduct => _p.getString(_kPremiumProduct);

  Future<void> setPremium(DateTime? until, String? productId) async {
    if (until == null) {
      await _p.remove(_kPremiumUntil);
      await _p.remove(_kPremiumProduct);
    } else {
      await _p.setString(_kPremiumUntil, until.toIso8601String());
      if (productId != null) await _p.setString(_kPremiumProduct, productId);
    }
  }

  /// A store purchase couldn't be verified yet (offline / Worker down):
  /// re-deliver it with a restore on the next start.
  bool get premiumVerifyPending => _p.getBool(_kPremiumVerifyPending) ?? false;
  Future<void> setPremiumVerifyPending(bool value) =>
      _p.setBool(_kPremiumVerifyPending, value);

  /// `yyyy-MM` the "monthly AI limit reached" sheet was last shown.
  String? get quotaSheetMonth => _p.getString(_kQuotaSheetMonth);
  Future<void> setQuotaSheetMonth(String month) =>
      _p.setString(_kQuotaSheetMonth, month);

  // ── Secure values ────────────────────────────────────────────────────────
  Future<String?> readSecure(String key) => _secure.read(key: key);
  Future<void> writeSecure(String key, String value) =>
      _secure.write(key: key, value: value);
  Future<void> deleteSecure(String key) => _secure.delete(key: key);

  /// Wipes preferences (used by "delete all data" in settings). Secure keys
  /// are deleted by their owners (e.g. the DB key store) so the order of
  /// destruction stays explicit.
  Future<void> clearAll() => _p.clear();
}
