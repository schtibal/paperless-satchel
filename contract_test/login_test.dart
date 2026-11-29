@Tags(['contract'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import '../tools/src/paperless_server.dart';
import 'support/server.dart';

void main() {
  final anonymous = PaperlessApi(serverUrl);

  test('imported users can log in, and always get the same token', () async {
    expect(await anonymous.login(admin.name, admin.password), adminApi.token);
    expect(
      await anonymous.login(reader.name, reader.password),
      readerApi.token,
    );
  });

  test('a wrong password is refused with 400', () async {
    final response = await anonymous.post('token/', {
      'username': admin.name,
      'password': 'wrong',
    });

    expect(response.status, 400);
    expect(response.object, contains('non_field_errors'));
  });

  test('a request without a token is refused with 401', () async {
    expect((await anonymous.get('documents/')).status, 401);
  });

  test('a request with an unknown token is refused with 401', () async {
    final api = PaperlessApi(serverUrl, token: '0' * 40);

    expect((await api.get('documents/')).status, 401);
  });
}
