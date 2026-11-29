import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';

/// Stands in for the native side of a plugin's method channel.
class FakeMethodChannel {
  FakeMethodChannel(String name) : _channel = MethodChannel(name);

  final MethodChannel _channel;
  final _answers = <String, Object? Function(Object? arguments)>{};

  /// Every call received, in order.
  final calls = <MethodCall>[];

  /// Sets the answer to [method].
  void answer(String method, Object? Function(Object? arguments) handler) {
    _answers[method] = handler;
  }

  /// Receives calls until the current test ends.
  void install() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_channel, _handle);
    addTearDown(() => messenger.setMockMethodCallHandler(_channel, null));
  }

  Future<Object?> _handle(MethodCall call) async {
    calls.add(call);
    final handler = _answers[call.method];
    if (handler == null) {
      throw MissingPluginException(
        'The test did not prepare an answer to ${call.method} '
        'on ${_channel.name}.',
      );
    }
    return handler(call.arguments);
  }
}
