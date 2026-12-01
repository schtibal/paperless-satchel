import 'package:paperless_satchel/core/lock/device_auth.dart';

const fakeAuthTexts = AuthTexts(title: 't', reason: 'r', cancel: 'c');

/// Answers as a test says, and remembers the prompts.
class FakeDeviceAuth implements DeviceAuth {
  bool available = true;
  AuthResult result = AuthResult.success;
  final prompts = <AuthTexts>[];

  /// Happens while the prompt shows.
  Future<void> Function()? during;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<AuthResult> authenticate(AuthTexts texts) async {
    prompts.add(texts);
    await during?.call();
    return available ? result : AuthResult.unavailable;
  }
}
