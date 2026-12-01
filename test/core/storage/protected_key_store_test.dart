import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/auth_prompts.dart';
import 'package:paperless_satchel/core/storage/protected_key_store.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_device_auth.dart';
import '../../support/fake_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMethodChannel channel;
  late FakeDeviceAuth auth;
  late AuthPrompts prompts;
  late ProtectedKeyStore store;
  final key = 'ab' * 32;

  void on(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  setUp(() {
    channel = FakeMethodChannel('plugins.it_nomads.com/flutter_secure_storage')
      ..answer('write', (_) => null)
      ..answer('containsKey', (_) => true)
      ..answer('read', (_) => key)
      ..answer('delete', (_) => null)
      ..install();
    auth = FakeDeviceAuth();
    prompts = AuthPrompts();
    store = DeviceProtectedKeyStore(
      auth: auth,
      prompts: prompts,
      texts: () => fakeAuthTexts,
    );
    on(TargetPlatform.android);
  });

  Object? argument(MethodCall call, String name) =>
      (call.arguments as Map<Object?, Object?>)[name];

  group('is available', () {
    test('on Android with a screen lock', () async {
      expect(await store.isAvailable(), isTrue);
    });

    test('not without a screen lock', () async {
      auth.available = false;
      expect(await store.isAvailable(), isFalse);
    });

    for (final platform in [TargetPlatform.iOS, TargetPlatform.windows]) {
      test('not on $platform', () async {
        on(platform);
        expect(await store.isAvailable(), isFalse);
      });
    }
  });

  test('writes, reads and deletes a key', () async {
    await store.write('name', key);
    expect(argument(channel.calls.first, 'key'), 'name');
    expect(argument(channel.calls.first, 'value'), key);
    expect(await store.read('name'), key);
    await store.delete('name');
    expect(channel.calls.last.method, 'delete');
    expect(argument(channel.calls.last, 'key'), 'name');
  });

  test('always asks for an authentication, apart from other secrets', () async {
    await store.write('name', key);
    await store.read('name');
    await store.delete('name');
    for (final call in channel.calls) {
      expect(
        argument(call, 'options'),
        allOf([
          containsPair('storageNamespace', 'protected_keys'),
          containsPair('keyCipherAlgorithm', 'AES_GCM_NoPadding'),
          containsPair('enforceBiometrics', 'true'),
          containsPair('requireBiometricsPerOperation', 'true'),
          containsPair('biometricType', 'biometricOrDeviceCredential'),
          // A destroyed key must not stay in the way of a new one.
          containsPair('resetOnError', 'true'),
          containsPair('migrateOnAlgorithmChange', 'false'),
          containsPair('biometricPromptTitle', fakeAuthTexts.title),
          containsPair('biometricPromptSubtitle', fakeAuthTexts.reason),
          containsPair('biometricPromptNegativeButton', fakeAuthTexts.cancel),
        ]),
        reason: call.method,
      );
    }
  });

  test('a prompt counts as one', () async {
    final shown = <String, bool>{};
    for (final method in ['write', 'read', 'delete']) {
      channel.answer(method, (_) {
        shown[method] = prompts.isShown;
        return null;
      });
    }
    await store.write('name', key);
    await store.read('name');
    await store.delete('name');
    expect(shown, {'write': true, 'read': true, 'delete': false});
    expect(prompts.isShown, isFalse);
  });

  test('a key that is gone is not there', () async {
    channel.answer('read', (_) => null);
    expect(await store.read('name'), isNull);
  });

  test('what the plugin says after a reset is not a key', () async {
    channel.answer('read', (_) => 'Data has been reset');
    expect(await store.read('name'), isNull);
  });

  test('a key that was not kept is an error', () async {
    channel.answer('containsKey', (_) => false);
    await expectLater(
      store.write('name', key),
      throwsA(isA<SecretStoreException>()),
    );
  });

  for (final method in ['write', 'read', 'delete']) {
    test('an error of $method does not repeat what the plugin said', () async {
      channel.answer(
        method,
        (_) => throw PlatformException(code: 'broken', message: key),
      );
      final action = switch (method) {
        'write' => () => store.write('name', key),
        'read' => () => store.read('name'),
        _ => () => store.delete('name'),
      };
      await expectLater(
        action(),
        throwsA(
          isA<SecretStoreException>().having(
            (error) => '$error',
            'text',
            isNot(contains(key)),
          ),
        ),
      );
      expect(prompts.isShown, isFalse);
    });
  }
}
