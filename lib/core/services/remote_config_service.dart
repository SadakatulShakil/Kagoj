import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Values the AI client reads. A plain value class so tests need no Firebase.
@immutable
class AiConfig {
  const AiConfig({
    this.enabled = true,
    this.proxyUrl = '',
    this.imageLongSide = 1024,
    this.imageTargetKb = 150,
    this.timeoutSeconds = 90,
    this.freeMonthlyQuota = 20,
    this.askAiEnabled = true,
    this.freeMonthlyAsks = 30,
    this.premiumEnabled = true,
  });

  /// Kill switch. False = papers still save, AI reading waits.
  final bool enabled;

  /// Base URL of the Cloudflare Worker, e.g. `https://kagoj-ai.<acct>.workers.dev`.
  /// Empty = not configured yet (treated like [enabled] = false).
  final String proxyUrl;

  /// Long side (px) of the copy sent for AI reading.
  final int imageLongSide;

  /// Target size of that copy; JPEG quality steps down until it fits.
  final int imageTargetKb;

  final int timeoutSeconds;

  /// For display only — the Worker enforces the real limit.
  final int freeMonthlyQuota;

  /// "Ask AI" in the Ask screen (local answers always work).
  final bool askAiEnabled;

  /// For display only — the Worker enforces `FREE_MONTHLY_ASKS`.
  final int freeMonthlyAsks;

  /// Shows Premium offers (upgrade banners, sheet, page buy buttons).
  /// Existing subscribers keep premium either way.
  final bool premiumEnabled;
}

/// Firebase Remote Config with in-code defaults. Never throws: without
/// Firebase (tests, iOS before GoogleService-Info.plist) the defaults apply.
class RemoteConfigService {
  RemoteConfigService._internal();
  static final RemoteConfigService _instance = RemoteConfigService._internal();
  factory RemoteConfigService() => _instance;

  static const kAiEnabled = 'ai_enabled';
  static const kAiProxyUrl = 'ai_proxy_url';
  static const kAiImageLongSide = 'ai_image_long_side';
  static const kAiImageTargetKb = 'ai_image_target_kb';
  static const kAiTimeoutSeconds = 'ai_timeout_seconds';
  static const kFreeMonthlyQuota = 'free_monthly_quota';
  static const kAskAiEnabled = 'ask_ai_enabled';
  static const kFreeMonthlyAsks = 'free_monthly_asks';
  static const kPremiumEnabled = 'premium_enabled';
  static const kMinSupportedVersion = 'min_supported_version';
  static const kPrivacyPolicyUrl = 'privacy_policy_url';

  static const defaults = AiConfig();

  static const Map<String, dynamic> _defaultMap = {
    kAiEnabled: true,
    kAiProxyUrl: '',
    kAiImageLongSide: 1024,
    kAiImageTargetKb: 150,
    kAiTimeoutSeconds: 90,
    kFreeMonthlyQuota: 20,
    kAskAiEnabled: true,
    kFreeMonthlyAsks: 30,
    kPremiumEnabled: true,
    kMinSupportedVersion: '1.0.0',
    kPrivacyPolicyUrl: '',
  };

  FirebaseRemoteConfig? _rc;

  /// Call after `Firebase.initializeApp()`; safe to call more than once.
  Future<void> init() async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 10),
          minimumFetchInterval: kReleaseMode
              ? const Duration(hours: 6)
              : const Duration(minutes: 1),
        ),
      );
      await rc.setDefaults(_defaultMap);
      _rc = rc;
      await rc.fetchAndActivate();
    } catch (e) {
      // Offline or Firebase missing: activated/default values still apply.
      debugPrint('RemoteConfigService.init: $e');
    }
  }

  AiConfig get ai {
    final rc = _rc;
    if (rc == null) return defaults;
    try {
      return AiConfig(
        enabled: rc.getBool(kAiEnabled),
        proxyUrl: rc.getString(kAiProxyUrl).trim(),
        imageLongSide: _positive(rc.getInt(kAiImageLongSide), 1024),
        imageTargetKb: _positive(rc.getInt(kAiImageTargetKb), 150),
        timeoutSeconds: _positive(rc.getInt(kAiTimeoutSeconds), 90),
        freeMonthlyQuota: _positive(rc.getInt(kFreeMonthlyQuota), 20),
        askAiEnabled: rc.getBool(kAskAiEnabled),
        freeMonthlyAsks: _positive(rc.getInt(kFreeMonthlyAsks), 30),
        premiumEnabled: rc.getBool(kPremiumEnabled),
      );
    } catch (e) {
      debugPrint('RemoteConfigService.ai: $e');
      return defaults;
    }
  }

  /// Web copy of the privacy policy (Settings links to it when set; the
  /// in-app page is always there).
  String get privacyUrl {
    try {
      return _rc?.getString(kPrivacyPolicyUrl).trim() ?? '';
    } catch (_) {
      return '';
    }
  }

  static int _positive(int v, int fallback) => v > 0 ? v : fallback;
}
