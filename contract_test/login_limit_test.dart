@Tags(['contract', 'login-limit'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/network/server_api.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

void main() {
  test('a sixth login within a minute is refused with 429', () async {
    final api = PaperlessApi(serverUrl);
    final responses = [
      for (var i = 0; i < 6; i++)
        await api.post('token/', {'username': 'nobody', 'password': 'wrong'}),
    ];

    expect(responses.map((response) => response.status), [
      ...List.filled(5, 400),
      429,
    ]);
    final wait = responses.last.headers.value(HttpHeaders.retryAfterHeader);
    expect(int.parse(wait!), inInclusiveRange(1, 60));
  });

  test('the app says that there were too many, and how long to wait', () async {
    final api = ServerApi(serverUrl: serverUrl, httpClient: createHttpClient());

    await expectLater(
      api.logIn(username: 'nobody', password: 'wrong'),
      throwsA(
        isA<TooManyRequestsException>().having(
          (error) => error.wait!.inSeconds,
          'wait',
          inInclusiveRange(1, 60),
        ),
      ),
    );
  });

  test('the limit does not affect requests with a token', () async {
    expect((await readerApi.get('documents/')).status, 200);
  });
}
