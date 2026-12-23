import 'package:get/get.dart';

import '../../../../core/security/app_lock_service.dart';
import '../../../../core/security/pin_hasher.dart';

enum PinStep { current, create, confirm }

/// Set the app-lock PIN (first time) or change it (current PIN first).
class AppLockSetupController extends GetxController {
  AppLockSetupController({AppLockService? lock})
    : lock = lock ?? Get.find<AppLockService>();

  final AppLockService lock;

  static const minLength = 4;
  static const maxLength = 6;

  late final step = (lock.enabled.value ? PinStep.current : PinStep.create).obs;
  final pin = ''.obs;

  /// Translation key of the last problem (wrong / mismatch).
  final error = RxnString();
  final busy = false.obs;

  /// Set when the flow finished: the PIN is saved.
  final done = false.obs;

  String _first = '';

  int get expectedLength => switch (step.value) {
    PinStep.current => lock.pinLength.value,
    PinStep.create => maxLength,
    PinStep.confirm => _first.length,
  };

  /// "OK" for a 4–5 digit new PIN (6 submits by itself).
  bool get canSubmitShort =>
      step.value == PinStep.create && pin.value.length >= minLength;

  String get titleKey => switch (step.value) {
    PinStep.current => 'lock_setup.current',
    PinStep.create => 'lock_setup.create',
    PinStep.confirm => 'lock_setup.confirm',
  };

  Future<void> digit(String d) async {
    if (busy.value || pin.value.length >= expectedLength) return;
    error.value = null;
    pin.value += d;
    if (pin.value.length == expectedLength) await submit();
  }

  void backspace() {
    if (pin.value.isEmpty) return;
    pin.value = pin.value.substring(0, pin.value.length - 1);
  }

  Future<void> submit() async {
    final value = pin.value;
    switch (step.value) {
      case PinStep.current:
        busy.value = true;
        final ok = await lock.checkPin(value);
        busy.value = false;
        pin.value = '';
        if (ok) {
          step.value = PinStep.create;
        } else {
          error.value = 'lock.wrong';
        }
      case PinStep.create:
        if (!PinHasher.isValidPin(value)) return;
        _first = value;
        pin.value = '';
        step.value = PinStep.confirm;
      case PinStep.confirm:
        pin.value = '';
        if (value != _first) {
          _first = '';
          step.value = PinStep.create;
          error.value = 'lock_setup.mismatch';
          return;
        }
        busy.value = true;
        final firstTime = !lock.enabled.value;
        try {
          // Fingerprint on by default when the phone has it.
          await lock.setPin(value, biometric: firstTime ? true : null);
          done.value = true;
        } finally {
          busy.value = false;
        }
    }
  }
}
