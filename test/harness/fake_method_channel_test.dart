import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';

import '../support/fake_method_channel.dart';

const _channel = MethodChannel('satchel.test/example');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('answers calls and records them', () async {
    final fake = FakeMethodChannel(_channel.name)
      ..answer('read', (arguments) => 'value of $arguments')
      ..install();

    expect(await _channel.invokeMethod<String>('read', 'key'), 'value of key');
    expect(fake.calls.single.method, 'read');
  });

  test('is removed after the test that installed it', () async {
    await expectLater(
      _channel.invokeMethod<String>('read', 'key'),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test('can fail as the platform would', () async {
    FakeMethodChannel(_channel.name)
      ..answer('read', (_) => throw PlatformException(code: 'locked'))
      ..install();

    await expectLater(
      _channel.invokeMethod<String>('read'),
      throwsA(isA<PlatformException>()),
    );
  });

  test('rejects a call that the test did not prepare for', () async {
    FakeMethodChannel(_channel.name).install();

    await expectLater(
      _channel.invokeMethod<void>('delete'),
      throwsA(isA<MissingPluginException>()),
    );
  });
}
