import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/login/presentation/login_prefill.dart';

import '../../../../tools/src/dev_server.dart' as tools;
import '../../../../tools/src/paperless_server.dart' as tools;

void main() {
  test('is empty without settings', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final prefill = container.read(loginPrefillProvider);
    expect(prefill.serverAddress, isEmpty);
    expect(prefill.username, isEmpty);
    expect(prefill.password, isEmpty);
  });

  test('has the address and the username', () {
    final prefill = devPrefill(
      server: 'https://docs.example.com/a',
      username: 'anna',
    );
    expect(prefill.serverAddress, 'https://docs.example.com/a');
    expect(prefill.username, 'anna');
    expect(prefill.password, isEmpty);
  });

  // Taken from the tools, so that the app cannot differ from them.
  for (final user in [tools.admin, tools.reader]) {
    for (final host in ['127.0.0.1', 'localhost', '10.0.2.2']) {
      for (final end in ['', '/']) {
        final server = 'http://$host:${tools.devPort}$end';
        test('has the password of ${user.name} for $server', () {
          final prefill = devPrefill(server: server, username: user.name);
          expect(prefill.serverAddress, server);
          expect(prefill.username, user.name);
          expect(prefill.password, user.password);
        });
      }
    }
  }

  for (final (server, username) in [
    ('http://127.0.0.1:8000', 'admin'),
    ('http://127.0.0.1', 'admin'),
    ('https://127.0.0.1:8010', 'admin'),
    ('127.0.0.1:8010', 'admin'),
    ('http://127.0.0.1:8010/other', 'admin'),
    ('http://127.0.0.1:8010?a=b', 'admin'),
    ('http://127.0.0.1:8010#a', 'admin'),
    ('http://anna@127.0.0.1:8010', 'admin'),
    ('http://192.168.1.2:8010', 'admin'),
    ('http://docs.example.com:8010', 'admin'),
    ('http://127.0.0.1.example.com:8010', 'admin'),
    ('http://127.0.0.1:8010', 'anna'),
    ('http://127.0.0.1:8010', ''),
    ('', 'admin'),
    ('http://[', 'admin'),
  ]) {
    test('has no password for "$username" at "$server"', () {
      final prefill = devPrefill(server: server, username: username);
      expect(prefill.serverAddress, server);
      expect(prefill.username, username);
      expect(prefill.password, isEmpty);
    });
  }
}
