import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:kagoj/core/security/app_lock_service.dart';
import 'package:kagoj/core/services/user_pref_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_biometrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late FakeBiometrics bio;
  late FakeSecureWindow window;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    UserPrefService().resetForTest();
    await UserPrefService().init();
    now = DateTime(2026, 12, 23, 10);
    bio = FakeBiometrics();
    window = FakeSecureWindow();
  });
  tearDown(Get.reset);

  AppLockService make() => Get.put<AppLockService>(
    AppLockService(
      biometrics: bio,
      secureWindow: window,
      clock: () => now,
      hashRounds: 10,
    ),
  );

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  void life(AppLockService s, AppLifecycleState state) =>
      s.didChangeAppLifecycleState(state);

  test('off by default: never locks', () async {
    final s = make();
    await settle();
    expect(s.locked.value, isFalse);
    life(s, AppLifecycleState.paused);
    now = now.add(const Duration(hours: 1));
    life(s, AppLifecycleState.resumed);
    expect(s.locked.value, isFalse);
    expect(window.calls, [false]);
  });

  test('set PIN → locked at next launch; PIN unlocks', () async {
    final s = make();
    await settle();
    await s.setPin('2580', biometric: true);
    expect(s.enabled.value, isTrue);
    expect(s.biometricEnabled.value, isTrue);
    expect(s.locked.value, isFalse, reason: 'setting it up does not lock');
    expect(window.calls.last, isTrue);
    expect(UserPrefService().lockPinLength, 4);

    Get.reset();
    final again = make();
    expect(again.locked.value, isTrue);
    expect(await again.unlockWithPin('0000'), isFalse);
    expect(again.locked.value, isTrue);
    expect(await again.unlockWithPin('2580'), isTrue);
    expect(again.locked.value, isFalse);
  });

  test('locks after the delay away, not before', () async {
    final s = make();
    await s.setPin('2580');
    // 30 s default.
    life(s, AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 10));
    life(s, AppLifecycleState.resumed);
    expect(s.locked.value, isFalse);

    life(s, AppLifecycleState.hidden);
    now = now.add(const Duration(seconds: 31));
    life(s, AppLifecycleState.resumed);
    expect(s.locked.value, isTrue);

    await s.unlockWithPin('2580');
    await s.setDelay(0);
    life(s, AppLifecycleState.paused);
    life(s, AppLifecycleState.resumed);
    expect(s.locked.value, isTrue, reason: 'immediately');
  });

  test('camera / share sheet: coming back does not lock', () async {
    final s = make();
    await s.setPin('2580');
    await s.setDelay(0);
    await s.whileAway(() async {
      life(s, AppLifecycleState.paused);
      now = now.add(const Duration(minutes: 2));
      life(s, AppLifecycleState.resumed);
    });
    expect(s.locked.value, isFalse);
  });

  test('5 wrong PINs → 30 s wait, then doubling; survives restart', () async {
    final s = make();
    await s.setPin('123456');
    for (var i = 0; i < 4; i++) {
      expect(await s.unlockWithPin('000000'), isFalse);
      expect(s.waitSeconds, 0);
    }
    expect(await s.unlockWithPin('000000'), isFalse);
    expect(s.waitSeconds, 31);
    // Right PIN refused while waiting.
    expect(await s.unlockWithPin('123456'), isFalse);

    Get.reset();
    final again = make();
    expect(again.waitSeconds, 31, reason: 'killing the app does not help');

    now = now.add(const Duration(seconds: 31));
    expect(await again.unlockWithPin('000000'), isFalse);
    expect(again.waitSeconds, 61);
    now = now.add(const Duration(seconds: 61));
    expect(await again.unlockWithPin('123456'), isTrue);
    expect(UserPrefService().lockFailedCount, 0);
  });

  test(
    'fingerprint: unlocks when on; ignored when off; cancel stays locked',
    () async {
      final s = make();
      await s.setPin('2580');
      s.locked.value = true;
      expect(await s.unlockWithBiometric('r'), isFalse);
      expect(bio.prompts, 0, reason: 'not enabled');

      await settle(); // availability probed
      await s.setBiometric(true);
      bio.succeed = false;
      expect(await s.unlockWithBiometric('r'), isFalse);
      expect(s.locked.value, isTrue);
      bio.succeed = true;
      expect(await s.unlockWithBiometric('r'), isTrue);
      expect(s.locked.value, isFalse);
    },
  );

  test('no biometrics on the phone: the switch stays off', () async {
    bio.available = false;
    final s = make();
    await settle();
    await s.setPin('2580');
    await s.setBiometric(true);
    expect(s.biometricEnabled.value, isFalse);
  });

  test('change PIN checks the old one; disable removes it', () async {
    final s = make();
    await s.setPin('2580');
    expect(await s.checkPin('2580'), isTrue);
    expect(await s.checkPin('1111'), isFalse);
    await s.setPin('13579');
    expect(await s.checkPin('13579'), isTrue);
    expect(s.pinLength.value, 5);
    await s.disable();
    expect(s.enabled.value, isFalse);
    expect(
      await UserPrefService().readSecure(UserPrefService.lockPinKey),
      isNull,
    );
    expect(window.calls.last, isFalse);
  });

  test('back while locked is swallowed; unlocked it is not', () async {
    final s = make();
    await s.setPin('2580');
    expect(await s.didPopRoute(), isFalse);
    s.locked.value = true;
    expect(await s.didPopRoute(), isTrue);
  });
}
