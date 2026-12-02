import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';

import '../../support/fake_http_client.dart';

const _token = 'secret-token';

void main() {
  late FakeHttpClient fake;
  late int refusals;

  ApiClient client({
    String server = 'https://docs.example.com',
    String? token = _token,
    Duration timeLimit = const Duration(seconds: 30),
  }) => ApiClient(
    serverUrl: Uri.parse(server),
    httpClient: fake,
    token: token,
    onTokenRefused: () => refusals++,
    timeLimit: timeLimit,
  );

  setUp(() {
    fake = FakeHttpClient();
    refusals = 0;
  });

  Future<Uri> address(
    String server,
    String path, [
    Map<String, String> query = const {},
  ]) async {
    await client(server: server).get(path, query: query);
    return fake.requests.last.url;
  }

  group('a request', () {
    test('goes to a path below the server', () async {
      expect(
        '${await address('http://docs.example.com:8000', 'documents/7/')}',
        'http://docs.example.com:8000/api/documents/7/',
      );
    });

    test('keeps the sub-path of the server', () async {
      expect(
        '${await address('https://example.com/a%20b/c', 'tags/')}',
        'https://example.com/a%20b/c/api/tags/',
      );
    });

    test('encodes the query', () async {
      final url = await address('https://example.com', 'tags/', {
        'query': 'a&b=c #ü',
      });
      expect(url.queryParameters, {'query': 'a&b=c #ü'});
      expect(url.fragment, isEmpty);
    });

    for (final path in [
      '/tags/',
      'tags',
      '../admin/',
      'https://other.example/',
      '//other.example/',
      'tags/?x=/',
    ]) {
      test('cannot leave the server by the path $path', () async {
        try {
          expect(
            (await address('https://example.com/p', path)).host,
            'example.com',
          );
          expect(fake.requests.last.url.path, startsWith('/p/api/'));
        } on ArgumentError {
          expect(fake.requests, isEmpty);
        }
      });
    }

    test('asks for API v10, sends the token, and follows nothing', () async {
      await client().get('tags/');
      final request = fake.requests.single;
      expect(request.headers['Accept'], 'application/json; version=10');
      expect(request.headers['Authorization'], 'Token $_token');
      expect(request.followRedirects, isFalse);
    });

    test('has no login without a token', () async {
      await client(token: null).get('tags/');
      expect(fake.requests.single.headers, isNot(contains('Authorization')));
    });

    test('can have a body', () async {
      await client().post('tags/', {'name': 'Müller'});
      final request = fake.requests.single as http.Request;
      expect(request.method, 'POST');
      expect(request.headers['Content-Type'], startsWith('application/json'));
      expect(jsonDecode(utf8.decode(request.bodyBytes)), {'name': 'Müller'});
    });
  });

  group('an answer', () {
    test('is read as UTF-8', () async {
      fake.answer = (_) => answer(200, '{"title":"領収書"}');
      expect(await client().get('tags/'), {'title': '領収書'});
    });

    final errors = <int, Matcher>{
      204: isA<UnexpectedAnswerException>(),
      301: isA<UnexpectedAnswerException>(),
      302: isA<UnexpectedAnswerException>(),
      400: isA<UnexpectedAnswerException>(),
      401: isA<TokenRefusedException>(),
      403: isA<NoPermissionException>(),
      404: isA<NotFoundException>(),
      406: isA<UnsupportedVersionException>(),
      429: isA<TooManyRequestsException>(),
      500: isA<ServerErrorException>(),
      502: isA<ServerErrorException>(),
    };
    for (final MapEntry(key: status, value: error) in errors.entries) {
      test('with status $status is an error, and is not sent again', () async {
        fake.answer = (_) => answer(status, '');
        await expectLater(client().get('tags/'), throwsA(error));
        expect(fake.requests, hasLength(1));
      });
    }

    test('that redirects makes no second request', () async {
      fake.answer = (_) => answer(
        302,
        '',
        headers: {'location': 'https://other.example/api/tags/'},
      );
      await expectLater(
        client().get('tags/'),
        throwsA(isA<UnexpectedAnswerException>()),
      );
      expect(fake.requests.single.url.host, 'docs.example.com');
    });

    for (final body in ['', '<html>', '[]', '"x"', '{"a":']) {
      test('"$body" does not parse', () async {
        fake.answer = (_) => answer(200, body);
        await expectLater(
          client().get('tags/'),
          throwsA(isA<UnexpectedAnswerException>()),
        );
      });
    }

    for (final (header, wait) in [
      ('42', const Duration(seconds: 42)),
      ('-1', null),
      ('soon', null),
      (null, null),
    ]) {
      test('says how long to wait: $header', () async {
        fake.answer = (_) => answer(429, '', headers: {'retry-after': ?header});
        await expectLater(
          client().get('tags/'),
          throwsA(
            isA<TooManyRequestsException>().having((e) => e.wait, 'wait', wait),
          ),
        );
      });
    }
  });

  group('an answer with GET', () {
    late List<ApiAnswer> heard;

    ApiClient listening(AnswerListener listener) => ApiClient(
      serverUrl: Uri.parse('https://docs.example.com'),
      httpClient: fake,
      token: _token,
      onAnswer: listener,
    );

    setUp(() => heard = []);

    test('is heard before the caller gets it', () async {
      fake.answer = (_) => answer(200, '{"id":7}');
      final hearing = Completer<void>();
      final before = DateTime.now();
      var returned = false;
      final result =
          listening((got) async {
            heard.add(got);
            await hearing.future;
          }).get('documents/7/', query: {'fields': 'id'}).then((json) {
            returned = true;
            return json;
          });
      await pumpEventQueue();
      expect(returned, isFalse);

      hearing.complete();
      expect(await result, {'id': 7});
      final got = heard.single;
      expect(got.path, 'documents/7/');
      expect(got.query, {'fields': 'id'});
      expect(got.json, {'id': 7});
      expect(got.sent.isBefore(before), isFalse);
      expect(got.sent.isAfter(DateTime.now()), isFalse);
    });

    test('of a page has the page in its query', () async {
      fake.answer = (_) => answer(200, '{"count":0,"next":null,"results":[]}');
      await listening((got) async => heard.add(got))
          .getPage('tags/', page: 2, pageSize: 25, item: (json) => json);

      expect(heard.single.query, {'page': '2', 'page_size': '25'});
    });

    test('"not found" is heard without JSON, and is still an error', () async {
      fake.answer = (_) => answer(404, '{"detail":"Not found."}');
      await expectLater(
        listening((got) async => heard.add(got)).get('tags/5/'),
        throwsA(isA<NotFoundException>()),
      );

      expect(heard.single.path, 'tags/5/');
      expect(heard.single.json, isNull);
    });

    test('other failures are not heard', () async {
      fake.answer = (_) => answer(500, '');
      await expectLater(
        listening((got) async => heard.add(got)).get('tags/'),
        throwsA(isA<ServerErrorException>()),
      );

      expect(heard, isEmpty);
    });

    test('reaches the caller when the listener fails', () async {
      fake.answer = (_) => answer(200, '{"id":7}');
      final client = listening((_) async => throw Exception('full disk'));

      expect(await client.get('tags/7/'), {'id': 7});
    });
  });

  group('a refused token', () {
    test('is reported', () async {
      fake.answer = (_) => answer(401, '');
      await expectLater(
        client().get('tags/'),
        throwsA(isA<TokenRefusedException>()),
      );
      expect(refusals, 1);
    });

    test('is not reported without a token', () async {
      fake.answer = (_) => answer(401, '');
      await expectLater(
        client(token: null).get('tags/'),
        throwsA(isA<UnexpectedAnswerException>()),
      );
      expect(refusals, 0);
    });

    test('is not reported for other errors', () async {
      for (final status in [403, 404, 500]) {
        fake.answer = (_) => answer(status, '');
        await expectLater(client().get('tags/'), throwsA(isA<ApiException>()));
      }
      fake.answer = (_) => throw const SocketException('down');
      await expectLater(client().get('tags/'), throwsA(isA<ApiException>()));
      expect(refusals, 0);
    });
  });

  group('a connection', () {
    final failures = <Exception, Matcher>{
      const SocketException('down'): isA<NoConnectionException>(),
      http.ClientException('closed'): isA<NoConnectionException>(),
      const HandshakeException('WRONG_VERSION_NUMBER'):
          isA<NoConnectionException>(),
      const HandshakeException('CERTIFICATE_VERIFY_FAILED'):
          isA<UntrustedCertificateException>(),
    };
    for (final MapEntry(key: failure, value: error) in failures.entries) {
      test('that fails with $failure is an error', () async {
        fake.answer = (_) => throw failure;
        await expectLater(client().get('tags/'), throwsA(error));
        expect(fake.requests, hasLength(1));
      });
    }

    test('that breaks during the answer is an error', () async {
      fake.answer = (_) => http.StreamedResponse(
        Stream.error(http.ClientException('closed')),
        200,
      );
      await expectLater(
        client().get('tags/'),
        throwsA(isA<NoConnectionException>()),
      );
    });
  });

  group('giving up', () {
    test('happens after the time limit', () async {
      fake.answer = (_) => Completer<http.StreamedResponse>().future;
      await expectLater(
        client(timeLimit: const Duration(milliseconds: 10)).get('tags/'),
        throwsA(isA<RequestTimeoutException>()),
      );
      expect(fake.aborted, 1);
    });

    test('happens when the answer does not end in time', () async {
      final body = StreamController<List<int>>();
      addTearDown(body.close);
      fake.answer = (_) => http.StreamedResponse(body.stream, 200);
      await expectLater(
        client(timeLimit: const Duration(milliseconds: 10)).get('tags/'),
        throwsA(isA<RequestTimeoutException>()),
      );
    });

    test('happens when the caller cancels', () async {
      fake.answer = (_) => Completer<http.StreamedResponse>().future;
      final cancel = Completer<void>();
      final result = expectLater(
        client().get('tags/', cancel: cancel.future),
        throwsA(isA<RequestCancelledException>()),
      );
      cancel.complete();
      await result;
      expect(fake.aborted, 1);
    });

    test('happens when the client closes, which refuses more', () async {
      fake.answer = (_) => Completer<http.StreamedResponse>().future;
      final closing = client();
      final result = expectLater(
        closing.get('tags/'),
        throwsA(isA<RequestCancelledException>()),
      );
      await pumpEventQueue();
      closing.close();
      await result;
      expect(fake.aborted, 1);

      await expectLater(
        closing.get('tags/'),
        throwsA(isA<RequestCancelledException>()),
      );
      expect(fake.requests, hasLength(1));
    });
  });

  test('errors hold nothing private', () async {
    const private = ['private-body', _token, 'docs.example.com', 'search-term'];
    final failures = <FutureOr<http.StreamedResponse> Function()>[
      for (final status in [200, 302, 400, 401, 403, 404, 406, 429, 500])
        () => answer(status, 'private-body'),
      () => throw http.ClientException(
        'x',
        Uri.parse('https://docs.example.com'),
      ),
      () => throw const SocketException('docs.example.com'),
      () => throw const HandshakeException('CERTIFICATE docs.example.com'),
    ];
    for (final failure in failures) {
      fake.answer = (_) => failure();
      try {
        await client().get('tags/', query: {'query': 'search-term'});
        fail('must not succeed');
      } on ApiException catch (error) {
        for (final text in private) {
          expect('$error', isNot(contains(text)));
        }
      }
    }
  });

  group('a file', () {
    Future<List<int>> file() =>
        client().getFile('documents/7/thumb/', type: 'image/');

    http.StreamedResponse image(
      int status, [
      List<int> bytes = const [0, 255, 3],
    ]) => http.StreamedResponse(
      Stream.value(bytes),
      status,
      headers: {'content-type': 'image/webp'},
    );

    test('is what the server answers', () async {
      fake.answer = (_) => image(200);
      expect(await file(), [0, 255, 3]);
      final request = fake.requests.single;
      expect(request.url.path, '/api/documents/7/thumb/');
      expect(request.headers['Authorization'], 'Token $_token');
      expect(request.followRedirects, isFalse);
    });

    test('of another type is an unexpected answer', () async {
      fake.answer = (_) => answer(200, '{}');
      await expectLater(file(), throwsA(isA<UnexpectedAnswerException>()));
    });

    test('without content is an unexpected answer', () async {
      fake.answer = (_) => image(200, []);
      await expectLater(file(), throwsA(isA<UnexpectedAnswerException>()));
    });

    test('that is not there is not found', () async {
      fake.answer = (_) => image(404);
      await expectLater(file(), throwsA(isA<NotFoundException>()));
    });

    test('with a refused token is reported', () async {
      fake.answer = (_) => image(401);
      await expectLater(file(), throwsA(isA<TokenRefusedException>()));
      expect(refusals, 1);
    });

    test('can be cancelled', () async {
      fake.answer = (_) => Completer<http.StreamedResponse>().future;
      await expectLater(
        client().getFile(
          'documents/7/thumb/',
          type: 'image/',
          cancel: Future.value(),
        ),
        throwsA(isA<RequestCancelledException>()),
      );
    });

    test('of another type is refused before its content', () async {
      var ended = false;
      final body = StreamController<List<int>>(onCancel: () => ended = true);
      addTearDown(() => unawaited(body.close()));
      fake.answer = (_) => http.StreamedResponse(
        body.stream,
        200,
        headers: {'content-type': 'text/plain'},
      );
      await expectLater(
        file().timeout(const Duration(seconds: 1)),
        throwsA(isA<WrongFileTypeException>()),
      );
      // Otherwise the connection would stay open.
      expect(ended, isTrue);
    });

    test('that is refused is not one of another type', () async {
      fake.answer = (_) => answer(403, '{}');
      await expectLater(file(), throwsA(isA<NoPermissionException>()));
    });

    for (final total in [3, null]) {
      test('tells its progress, of $total bytes', () async {
        fake.answer = (_) => http.StreamedResponse(
          Stream.fromIterable([
            [1],
            [2, 3],
          ]),
          200,
          contentLength: total,
          headers: {'content-type': 'image/webp'},
        );
        final progress = <(int, int?)>[];
        await client().getFile(
          'documents/7/thumb/',
          type: 'image/',
          onProgress: (received, total) => progress.add((received, total)),
        );
        expect(progress, [(0, total), (1, total), (3, total)]);
      });
    }

    test('may take longer than the time limit while data comes', () async {
      fake.answer = (_) => http.StreamedResponse(
        Stream.periodic(
          const Duration(milliseconds: 100),
          (count) => [count],
        ).take(8),
        200,
        headers: {'content-type': 'image/webp'},
      );
      expect(
        await client(timeLimit: const Duration(milliseconds: 400))
            .getFile('documents/7/thumb/', type: 'image/'),
        hasLength(8),
      );
    });

    test('is given up when no more data comes', () async {
      final body = StreamController<List<int>>()..add([1]);
      addTearDown(() => unawaited(body.close()));
      fake.answer = (_) => http.StreamedResponse(
        body.stream,
        200,
        headers: {'content-type': 'image/webp'},
      );
      await expectLater(
        client(timeLimit: const Duration(milliseconds: 100))
            .getFile('documents/7/thumb/', type: 'image/'),
        throwsA(isA<RequestTimeoutException>()),
      );
      expect(fake.aborted, 1);
    });

    test('whose connection breaks is no connection', () async {
      final body = StreamController<List<int>>()
        ..add([1])
        ..addError(http.ClientException('private'));
      addTearDown(() => unawaited(body.close()));
      fake.answer = (_) => http.StreamedResponse(
        body.stream,
        200,
        headers: {'content-type': 'image/webp'},
      );
      await expectLater(file(), throwsA(isA<NoConnectionException>()));
    });
  });
}
