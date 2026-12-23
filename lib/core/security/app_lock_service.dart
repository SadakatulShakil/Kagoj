import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../services/user_pref_service.dart';
import 'biometric_gateway.dart';
import 'pin_hasher.dart';

/// App lock (PIN + optional fingerprint). While [locked] the lock screen
/// covers every route (see `KagojApp`'s builder); nothing underneath is
/// reachable. Locks at launch and after [UserPrefService.lockDelaySeconds]
/// away. 5 wrong PINs → wait 30 s, doubling per further miss (max 1 h).
class AppLockService extends GetxService with WidgetsBindingObserver {
  AppLockService({
    BiometricGateway? biometrics,
    SecureWindow secureWindow = const SecureWindow(),
    UserPrefService? prefs,
    DateTime Function()? clock,
    this.hashRounds = PinHasher.iterations,
  }) : biometrics = biometrics ?? LocalAuthGateway(),
       _secureWindow = secureWindow,
       _prefs = prefs ?? UserPrefService(),
       _clock = clock ?? DateTime.now;

  static const freeTries = 5;
  static const firstWait = Duration(seconds: 30);
  static const maxWait = Duration(hours: 1);
  static const delayChoices = [0, 30, 60, 300];

  final BiometricGateway biometrics;
  final SecureWindow _secureWindow;
  final UserPrefService _prefs;
  final DateTime Function() _clock;

  /// Lower in tests (hashing is deliberately slow).
  final int hashRounds;

  final locked = false.obs;
  final enabled = false.obs;
  final biometricEnabled = false.obs;
  final delaySeconds = 30.obs;
  final pinLength = 4.obs;
  final biometricAvailable = false.obs;

  /// Wrong-try wait end (lock screen counts down).
  final blockedUntil = Rxn<DateTime>();

  DateTime? _awaySince;
  bool _authenticating = false;
  int _suspended = 0;

  @override
  void onInit() {
    super.onInit();
    enabled.value = _prefs.lockEnabled;
    biometricEnabled.value = _prefs.lockBiometric;
    delaySeconds.value = _prefs.lockDelaySeconds;
    pinLength.value = _prefs.lockPinLength;
    blockedUntil.value = _activeBlock(_prefs.lockBlockedUntil);
    locked.value = enabled.value;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_secureWindow.setSecure(enabled.value));
    unawaited(_refreshBiometrics());
  }

  Future<void> _refreshBiometrics() async {
    biometricAvailable.value = await biometrics.isAvailable();
  }

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!enabled.value || _authenticating || _suspended > 0) return;
    switch (state) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _awaySince ??= _clock();
      case AppLifecycleState.resumed:
        final since = _awaySince;
        _awaySince = null;
        if (since != null &&
            _clock().difference(since).inSeconds >= delaySeconds.value) {
          locked.value = true;
        }
        unawaited(_refreshBiometrics());
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  /// Back while locked: leave the app instead of popping the (hidden)
  /// screens underneath. Registered before the app's own observer, so it is
  /// asked first.
  @override
  Future<bool> didPopRoute() async {
    if (!locked.value) return false;
    await SystemNavigator.pop();
    return true;
  }

  /// [whileAway] on the running service, or just [task] (tests, lock off).
  static Future<T> away<T>(Future<T> Function() task) =>
      Get.isRegistered<AppLockService>()
      ? Get.find<AppLockService>().whileAway(task)
      : task();

  /// Runs [task] (camera, file picker, share sheet) without locking when
  /// the app comes back from it.
  Future<T> whileAway<T>(Future<T> Function() task) async {
    _suspended++;
    try {
      return await task();
    } finally {
      _suspended--;
      _awaySince = null;
    }
  }

  // ── Unlock ────────────────────────────────────────────────────────────────

  /// Seconds left of the wrong-try wait (0 = may try).
  int get waitSeconds {
    final until = _activeBlock(blockedUntil.value);
    return until == null ? 0 : until.difference(_clock()).inSeconds + 1;
  }

  /// False when wrong or while waiting.
  Future<bool> unlockWithPin(String pin) async {
    if (waitSeconds > 0) return false;
    final stored = await _prefs.readSecure(UserPrefService.lockPinKey);
    if (stored != null && await PinHasher.verify(pin, stored)) {
      await _prefs.setLockFailures(0, null);
      blockedUntil.value = null;
      locked.value = false;
      return true;
    }
    final failed = _prefs.lockFailedCount + 1;
    DateTime? until;
    if (failed >= freeTries) {
      final factor = pow(2, failed - freeTries).toInt();
      final wait = firstWait * factor;
      until = _clock().add(wait > maxWait ? maxWait : wait);
    }
    await _prefs.setLockFailures(failed, until);
    blockedUntil.value = until;
    return false;
  }

  Future<bool> unlockWithBiometric(String reason) async {
    if (!biometricEnabled.value || _authenticating) return false;
    _authenticating = true;
    try {
      final ok = await biometrics.authenticate(reason);
      if (ok) {
        await _prefs.setLockFailures(0, null);
        blockedUntil.value = null;
        locked.value = false;
      }
      return ok;
    } finally {
      _authenticating = false;
      _awaySince = null;
    }
  }

  // ── Settings ──────────────────────────────────────────────────────────────

  /// Turns the lock on (or changes the PIN when already on).
  Future<void> setPin(String pin, {bool? biometric}) async {
    if (!PinHasher.isValidPin(pin)) {
      throw ArgumentError('PIN must be 4–6 digits');
    }
    final hash = await PinHasher.hash(pin, rounds: hashRounds);
    await _prefs.writeSecure(UserPrefService.lockPinKey, hash);
    await _prefs.setLockPinLength(pin.length);
    pinLength.value = pin.length;
    await _prefs.setLockFailures(0, null);
    await _prefs.setLockEnabled(true);
    enabled.value = true;
    blockedUntil.value = null;
    if (biometric != null) await setBiometric(biometric);
    await _secureWindow.setSecure(true);
  }

  Future<bool> checkPin(String pin) async {
    final stored = await _prefs.readSecure(UserPrefService.lockPinKey);
    return stored != null && await PinHasher.verify(pin, stored);
  }

  Future<void> disable() async {
    await _prefs.deleteSecure(UserPrefService.lockPinKey);
    await _prefs.setLockEnabled(false);
    await _prefs.setLockBiometric(false);
    await _prefs.setLockFailures(0, null);
    enabled.value = false;
    biometricEnabled.value = false;
    locked.value = false;
    blockedUntil.value = null;
    await _secureWindow.setSecure(false);
  }

  Future<void> setBiometric(bool value) async {
    biometricEnabled.value = value && biometricAvailable.value;
    await _prefs.setLockBiometric(biometricEnabled.value);
  }

  Future<void> setDelay(int seconds) async {
    delaySeconds.value = seconds;
    await _prefs.setLockDelaySeconds(seconds);
  }

  /// After "delete all data" (prefs and PIN already gone).
  Future<void> resetAfterWipe() async {
    enabled.value = false;
    biometricEnabled.value = false;
    locked.value = false;
    blockedUntil.value = null;
    delaySeconds.value = 30;
    await _secureWindow.setSecure(false);
  }

  DateTime? _activeBlock(DateTime? until) =>
      until != null && until.isAfter(_clock()) ? until : null;

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }
}
