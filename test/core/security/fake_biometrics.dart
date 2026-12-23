import 'package:kagoj/core/security/biometric_gateway.dart';

class FakeBiometrics implements BiometricGateway {
  FakeBiometrics({this.available = true, this.succeed = true});

  bool available;
  bool succeed;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return succeed;
  }
}

class FakeSecureWindow extends SecureWindow {
  FakeSecureWindow();
  final calls = <bool>[];

  @override
  Future<void> setSecure(bool secure) async => calls.add(secure);
}
