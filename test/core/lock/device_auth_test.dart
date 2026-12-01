import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';

import '../../support/fake_device_auth.dart';

class _FakeLocalAuth implements LocalAuthentication {
  Object? error;
  bool supported = true;
  bool passes = true;
  Invocation? call;

  @override
  Future<bool> isDeviceSupported() async {
    if (error case final error?) return Future.error(error);
    return supported;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) {
    call = invocation;
    if (error case final error?) return Future<bool>.error(error);
    return Future.value(passes);
  }
}

void main() {
  late _FakeLocalAuth plugin;
  late LocalDeviceAuth auth;

  setUp(() {
    plugin = _FakeLocalAuth();
    auth = LocalDeviceAuth(plugin);
  });

  test('is available when the device has a screen lock', () async {
    expect(await auth.isAvailable(), isTrue);
    plugin.supported = false;
    expect(await auth.isAvailable(), isFalse);
  });

  test('is not available when the plugin fails', () async {
    for (final error in [
      PlatformException(code: 'x'),
      MissingPluginException(),
      const LocalAuthException(code: LocalAuthExceptionCode.unknownError),
    ]) {
      plugin.error = error;
      expect(await auth.isAvailable(), isFalse);
    }
  });

  test('offers the screen lock too, with the texts of the app', () async {
    expect(await auth.authenticate(fakeAuthTexts), AuthResult.success);
    final named = plugin.call!.namedArguments;
    expect(named[#localizedReason], 'r');
    expect(named[#biometricOnly] ?? false, isFalse);
    final messages = named[#authMessages] as Iterable;
    final android = messages.whereType<AndroidAuthMessages>().single;
    expect(android.signInTitle, 't');
    expect(android.cancelButton, 'c');
  });

  test('a failure and an error are failures', () async {
    plugin.passes = false;
    expect(await auth.authenticate(fakeAuthTexts), AuthResult.failed);
    for (final error in [
      const LocalAuthException(code: LocalAuthExceptionCode.userCanceled),
      const LocalAuthException(code: LocalAuthExceptionCode.temporaryLockout),
      const LocalAuthException(code: LocalAuthExceptionCode.unknownError),
      PlatformException(code: 'x'),
      MissingPluginException(),
    ]) {
      plugin.error = error;
      expect(await auth.authenticate(fakeAuthTexts), AuthResult.failed);
    }
  });

  test('says when there is no screen lock', () async {
    plugin.error = const LocalAuthException(
      code: LocalAuthExceptionCode.noCredentialsSet,
    );
    expect(await auth.authenticate(fakeAuthTexts), AuthResult.unavailable);
  });
}
