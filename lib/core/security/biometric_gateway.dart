import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint / face unlock, behind an interface so tests use a fake.
abstract interface class BiometricGateway {
  /// The phone has biometrics enrolled and usable.
  Future<bool> isAvailable();

  /// Shows the system prompt; true only on success (cancel / error = false).
  Future<bool> authenticate(String reason);
}

class LocalAuthGateway implements BiometricGateway {
  LocalAuthGateway([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported() || !await _auth.canCheckBiometrics) {
        return false;
      }
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (e) {
      debugPrint('Biometrics unavailable: $e');
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        // PIN is our own fallback; the device credential would bypass it.
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (e) {
      // Cancelled, locked out by the OS, not enrolled, …
      debugPrint('Biometric auth failed: $e');
      return false;
    }
  }
}

/// Android `FLAG_SECURE` (MainActivity channel): hides the app's preview in
/// Recents and blocks screenshots while the app lock is on.
class SecureWindow {
  const SecureWindow();

  static const _channel = MethodChannel('kagoj/secure_window');

  Future<void> setSecure(bool secure) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('setSecure', secure);
    } on MissingPluginException {
      // Tests / other embedders.
    } on PlatformException catch (e) {
      debugPrint('FLAG_SECURE: $e');
    }
  }
}
