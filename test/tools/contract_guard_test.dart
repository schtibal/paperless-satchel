import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../contract_test/support/guard.dart';
import '../../tools/src/paperless_api.dart';
import '../../tools/src/server_name.dart';

void main() {
  const name = 'satchel-test-1764500000-0a1b2c3d';
  const valid = {
    'SATCHEL_TEST_URL': 'http://127.0.0.1:50123',
    'SATCHEL_TEST_SERVER': name,
    'SATCHEL_TEST_ADMIN_TOKEN': 'admin-token',
    'SATCHEL_TEST_READER_TOKEN': 'reader-token',
  };

  late List<(Uri, String)> asked;
  setUp(() => asked = []);

  Future<TestSettings> check(
    Map<String, String> environment, {
    bool answer = true,
  }) => checkedSettings(
    environment,
    showsName: (url, name) async {
      asked.add((url, name));
      return answer;
    },
  );

  Matcher refuses(String text) => throwsA(
    isA<StateError>().having(
      (error) => error.message,
      'message',
      contains(text),
    ),
  );

  test('accepts the server of the test run', () async {
    final settings = await check(valid);

    expect(settings.url, Uri.parse('http://127.0.0.1:50123'));
    expect(settings.adminToken, 'admin-token');
    expect(settings.readerToken, 'reader-token');
    expect(asked, [(settings.url, name)]);
  });

  group('refuses, without sending anything,', () {
    tearDown(() => expect(asked, isEmpty));

    for (final url in [
      'https://paperless.example.com',
      'http://paperless.example.com:8000',
      'http://192.0.2.1:8000',
      'http://0.0.0.0:8000',
      'http://localhost:8000',
      'http://[::1]:8000',
      'http://127.0.0.1',
      'https://127.0.0.1:8000',
      'http://127.0.0.1:8000/',
      'http://127.0.0.1:8000/paperless',
      'http://127.0.0.1:8000?next=x',
      'http://127.0.0.1:8000@paperless.example.com',
      'http://user@127.0.0.1:8000',
      'http://127.0.0.1.example.com:8000',
      'http://127.0.0.1:8000\n',
      'http://127.0.0.1:0',
      'http://127.0.0.1:65536',
      '',
    ]) {
      test('the address "${url.trim()}"', () async {
        await expectLater(
          check({...valid, 'SATCHEL_TEST_URL': url}),
          refuses('this computer'),
        );
      });
    }

    for (final other in ['satchel-dev', 'Paperless-ngx', '', '$name-x']) {
      test('the name "$other"', () async {
        await expectLater(
          check({...valid, 'SATCHEL_TEST_SERVER': other}),
          refuses('not a test server'),
        );
      });
    }

    for (final setting in valid.keys) {
      test('a missing $setting', () async {
        await expectLater(
          check({...valid}..remove(setting)),
          refuses('$setting is not set'),
        );
      });
    }
  });

  test('refuses a server that does not show the name', () async {
    await expectLater(check(valid, answer: false), refuses('does not show'));
  });

  test('errors hold no token', () async {
    await expectLater(
      check(valid, answer: false),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          isNot(contains('-token')),
        ),
      ),
    );
  });

  group('pageShowsName', () {
    test('finds the name as the text of an element', () {
      expect(pageShowsName('<span class="x">$name</span>', name), isTrue);
      expect(pageShowsName('<span>\n  $name\n</span>', name), isTrue);
    });

    test('does not find it as part of other text', () {
      expect(pageShowsName('<span>${name}0</span>', name), isFalse);
      expect(pageShowsName('<a href="?next=$name">x</a>', name), isFalse);
      expect(pageShowsName('<span>satchel-dev</span>', name), isFalse);
      expect(pageShowsName('', name), isFalse);
    });
  });

  group('requests', () {
    final client = _RecordingClient();

    test('ignore proxy settings', () {
      HttpOverrides.runZoned(directHttpClient, createHttpClient: (_) => client);

      expect(client.proxy!(Uri.parse('http://127.0.0.1:50123')), 'DIRECT');
    });
  });
}

class _RecordingClient extends Fake implements HttpClient {
  String Function(Uri url)? proxy;

  @override
  set findProxy(String Function(Uri url)? value) => proxy = value;

  @override
  set connectionTimeout(Duration? value) {}
}
