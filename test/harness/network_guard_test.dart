import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/network_guard.dart';

final _blocked = throwsA(isA<NetworkBlockedError>());

// These rely on test/flutter_test_config.dart having installed the guard.
void main() {
  group('in a plain test', () {
    test('blocks HTTP', () {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));

      expect(client.getUrl(Uri.parse('http://127.0.0.1:9/')), _blocked);
    });

    test('blocks HTTPS', () {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));

      expect(client.getUrl(Uri.parse('https://127.0.0.1:9/')), _blocked);
    });

    test('blocks sockets', () {
      expect(() => Socket.connect('127.0.0.1', 9), _blocked);
      expect(() => Socket.startConnect('127.0.0.1', 9), _blocked);
    });

    test('blocks local servers', () {
      expect(() => ServerSocket.bind('127.0.0.1', 0), _blocked);
      expect(() => HttpServer.bind('127.0.0.1', 0), _blocked);
    });
  });

  // flutter_test replaces the HTTP client with one that answers 400 to
  // everything, which can hide a request.
  testWidgets('blocks HTTP in a widget test', (tester) async {
    await tester.runAsync(() async {
      final client = HttpClient();
      addTearDown(() => client.close(force: true));

      await expectLater(
        client.getUrl(Uri.parse('http://127.0.0.1:9/')),
        _blocked,
      );
    });
  });

  testWidgets('blocks sockets in a widget test', (tester) async {
    await tester.runAsync(() async {
      await expectLater(() => Socket.connect('127.0.0.1', 9), _blocked);
    });
  });

  test('restores the previous state', () {
    final http = HttpOverrides.current;
    final io = IOOverrides.current;

    final restore = installNetworkGuard();
    expect(HttpOverrides.current, isNot(same(http)));
    expect(IOOverrides.current, isNot(same(io)));
    restore();

    expect(HttpOverrides.current, same(http));
    expect(IOOverrides.current, same(io));
  });
}
