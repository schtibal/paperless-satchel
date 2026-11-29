import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMethodChannel channel;
  final store = DeviceSecretStore();

  setUp(() {
    channel = FakeMethodChannel('plugins.it_nomads.com/flutter_secure_storage')
      ..install();
  });

  Object? argument(String name) =>
      (channel.calls.single.arguments as Map<Object?, Object?>)[name];

  test('reads a secret', () async {
    channel.answer('read', (_) => 'value');
    expect(await store.read('name'), 'value');
    expect(argument('key'), 'name');
  });

  test('writes and deletes a secret', () async {
    channel
      ..answer('write', (_) => null)
      ..answer('delete', (_) => null);
    await store.write('name', 'value');
    expect(argument('value'), 'value');
    channel.calls.clear();
    await store.delete('name');
    expect(argument('key'), 'name');
  });

  test('lists the names', () async {
    channel.answer('readAll', (_) => {'a': '1', 'b': '2'});
    expect(await store.names(), {'a', 'b'});
  });

  test('a read error must not delete everything on Android', () async {
    channel.answer('read', (_) => null);
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await store.read('name');
    expect(argument('options'), containsPair('resetOnError', 'false'));
  });

  test('secrets stay on this device on iOS', () async {
    channel.answer('read', (_) => null);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await store.read('name');
    expect(
      argument('options'),
      allOf(
        containsPair('accessibility', 'first_unlock_this_device'),
        containsPair('synchronizable', 'false'),
      ),
    );
  });

  test('an error does not repeat what the plugin said', () async {
    channel.answer(
      'read',
      (_) => throw PlatformException(code: 'broken', message: 'secret'),
    );
    await expectLater(
      store.read('name'),
      throwsA(
        isA<SecretStoreException>().having(
          (error) => '$error',
          'text',
          allOf(contains('broken'), isNot(contains('secret'))),
        ),
      ),
    );
  });
}
