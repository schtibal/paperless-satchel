@Tags(['contract'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

void main() {
  PaperlessApi withVersion(int? version) =>
      PaperlessApi(serverUrl, token: readerApi.token, version: version);

  test('responses name the server and newest API versions', () async {
    final response = await readerApi.get('documents/');

    expect(response.headers.value('x-version'), '3.5.1');
    expect(response.headers.value('x-api-version'), '10');
  });

  for (final version in [9, 10, null]) {
    test('API version $version is accepted', () async {
      final response = await withVersion(version).get('documents/');

      expect(response.status, 200);
    });
  }

  for (final version in [8, 11]) {
    test('API version $version is refused', () async {
      final response = await withVersion(version).get('documents/');

      expect(response.status, 406);
    });
  }
}
