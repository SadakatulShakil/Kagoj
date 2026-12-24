import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/security/app_lock_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../core/widgets/app_logo.dart';
import '../widgets/pin_pad.dart';

/// Covers every route while the app is locked (`KagojApp` builder).
class LockGate extends StatelessWidget {
  const LockGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<AppLockService>()) return child;
    final lock = Get.find<AppLockService>();
    return Obx(
      () => Stack(
        children: [
          // Hidden from accessibility while locked; still mounted so the
          // app's state (and navigation underneath) survives.
          ExcludeSemantics(excluding: lock.locked.value, child: child),
          if (lock.locked.value) LockScreen(service: lock),
        ],
      ),
    );
  }
}

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.service});

  final AppLockService service;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  bool _error = false;
  bool _checking = false;
  Timer? _tick;

  AppLockService get _lock => widget.service;

  @override
  void initState() {
    super.initState();
    _startTicking();
    // Offer the fingerprint straight away.
    if (_lock.biometricEnabled.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
    }
  }

  void _startTicking() {
    _tick?.cancel();
    if (_lock.waitSeconds > 0) {
      _tick = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() {});
        if (_lock.waitSeconds <= 0) t.cancel();
      });
    }
  }

  Future<void> _biometric() async {
    if (!mounted || _checking) return;
    await _lock.unlockWithBiometric('lock.biometric_reason'.tr);
  }

  Future<void> _digit(String d) async {
    if (_checking || _lock.waitSeconds > 0) return;
    if (_pin.length >= _lock.pinLength.value) return;
    setState(() {
      _pin += d;
      _error = false;
    });
    if (_pin.length < _lock.pinLength.value) return;
    setState(() => _checking = true);
    final ok = await _lock.unlockWithPin(_pin);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _pin = '';
      _error = !ok;
    });
    if (!ok) _startTicking();
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
      _error = false;
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wait = _lock.waitSeconds;
    final String? message = wait > 0
        ? 'lock.wait'.trParams({'s': BanglaNumber.localizeDigits('$wait')})
        : _error
        ? 'lock.wrong'.tr
        : null;
    return Material(
      key: const Key('lock_screen'),
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(vertical: 24.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppLogo(size: 64, showName: false),
                SizedBox(height: 16.h),
                Text(
                  'lock.title'.tr,
                  style: AppFonts.style(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 20.h),
                PinDots(
                  length: _lock.pinLength.value,
                  filled: _pin.length,
                  error: _error,
                ),
                SizedBox(
                  height: 36.h,
                  child: Center(
                    child: message == null
                        ? null
                        : Text(
                            message,
                            key: const Key('lock_message'),
                            textAlign: TextAlign.center,
                            style: AppFonts.style(
                              fontSize: 13.sp,
                              color: AppColors.danger,
                            ),
                          ),
                  ),
                ),
                PinPad(
                  enabled: wait <= 0 && !_checking,
                  onDigit: _digit,
                  onBackspace: _backspace,
                  extra: _lock.biometricEnabled.value
                      ? IconButton(
                          key: const Key('lock_biometric'),
                          iconSize: 32.r,
                          // No tooltip: the lock screen sits above the
                          // Navigator, so there is no Overlay for one.
                          onPressed: _biometric,
                          icon: Icon(
                            Icons.fingerprint_rounded,
                            semanticLabel: 'lock.use_biometric'.tr,
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
