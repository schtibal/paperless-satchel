import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/server_api.dart';

import '../../support/fake_http_client.dart';
import '../../support/schema_samples.dart';

void main() {
  late FakeHttpClient fake;
  late ServerApi api;

  setUp(() {
    fake = FakeHttpClient();
    api = ServerApi(
      serverUrl: Uri.parse('https://example.com/paperless'),
      httpClient: fake,
    );
  });

  group('the check', () {
    test('accepts a paperless-ngx server', () async {
      fake.answer = (_) =>
          answer(405, '{}', headers: {'allow': 'POST, OPTIONS'});
      await api.check();

      final request = fake.requests.single;
      expect(request.method, 'GET');
      expect('${request.url}', 'https://example.com/paperless/api/token/');
      expect(request.headers, isNot(contains('Authorization')));
    });

    test('says when the server lacks API v10', () async {
      fake.answer = (_) => answer(406, '{}');
      await expectLater(
        api.check(),
        throwsA(isA<UnsupportedVersionException>()),
      );
    });

    test('says when the server is out of order', () async {
      fake.answer = (_) =>
          answer(502, '', headers: {'content-type': 'text/html'});
      await expectLater(api.check(), throwsA(isA<ServerErrorException>()));
    });

    final others = {
      'a page': answer(200, '', headers: {'content-type': 'text/html'}),
      'JSON': answer(200, '{}'),
      'a redirect': answer(302, '', headers: {'location': 'https://x.example'}),
      'not found': answer(404, '{}'),
      'a login page': answer(401, '{}'),
      'another 405': answer(405, '{}', headers: {'allow': 'PUT'}),
      'a 405 without JSON': answer(
        405,
        '',
        headers: {'content-type': 'text/html', 'allow': 'POST'},
      ),
      'a 406 without JSON': answer(
        406,
        '',
        headers: {'content-type': 'text/html'},
      ),
    };
    for (final MapEntry(:key, :value) in others.entries) {
      test('refuses a server that answers with $key', () async {
        fake.answer = (_) => value;
        await expectLater(api.check(), throwsA(isA<NotPaperlessException>()));
        expect(fake.requests, hasLength(1));
      });
    }
  });

  group('the login', () {
    Future<String> logIn() => api.logIn(username: 'user', password: 'pässword');

    test('returns the token', () async {
      fake.answer = (_) => answer(200, '{"token":"abc"}');
      expect(await logIn(), 'abc');

      final request = fake.requests.single as http.Request;
      expect(request.method, 'POST');
      expect('${request.url}', 'https://example.com/paperless/api/token/');
      expect(jsonDecode(utf8.decode(request.bodyBytes)), {
        'username': 'user',
        'password': 'pässword',
      });
    });

    test('reads the token as the saved schema has it', () async {
      final sample = schemaSamples(readSchema('PaperlessAuthToken'), ['token']);
      fake.answer = (_) => answer(200, jsonEncode(sample.single));
      expect(await logIn(), sample.single['token']);
    });

    final errors = {
      'a wrong login': (answer(400, '{}'), isA<WrongLoginException>()),
      'the limit': (answer(429, '{}'), isA<TooManyRequestsException>()),
      'the version': (answer(406, '{}'), isA<UnsupportedVersionException>()),
      'a 400 that is not from the API': (
        answer(400, '', headers: {'content-type': 'text/html'}),
        isA<UnexpectedAnswerException>(),
      ),
      'no token': (answer(200, '{}'), isA<UnexpectedAnswerException>()),
      'an empty token': (
        answer(200, '{"token":""}'),
        isA<UnexpectedAnswerException>(),
      ),
      'a token that does not fit in a header': (
        answer(200, r'{"token":"a\nb"}'),
        isA<UnexpectedAnswerException>(),
      ),
      'a redirect': (answer(302, ''), isA<UnexpectedAnswerException>()),
    };
    for (final MapEntry(:key, value: (response, error)) in errors.entries) {
      test('fails with $key', () async {
        fake.answer = (_) => response;
        await expectLater(logIn(), throwsA(error));
        expect(fake.requests, hasLength(1));
      });
    }
  });
}
