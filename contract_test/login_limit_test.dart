@Tags(['contract', 'login-limit'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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

  test('the limit does not affect requests with a token', () async {
    expect((await readerApi.get('documents/')).status, 200);
  });
}
