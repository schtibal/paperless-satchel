@Tags(['contract'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

void main() {
  Future<Object?> idOf(PaperlessApi api, String title) async {
    final response = await api.get('documents/', {'title__iexact': title});
    return expectStatus(response, 200).results.single['id'];
  }

  test('documents of others look as if they do not exist', () async {
    final id = await idOf(adminApi, 'Private to the admin');

    expect((await readerApi.get('documents/$id/')).status, 404);
  });

  test('users without the permission cannot change documents', () async {
    final id = await idOf(readerApi, 'No details');
    final response = await readerApi.patch('documents/$id/', {'title': 'x'});

    expect(response.status, 403);
  });

  test('the server lists what a user may do', () async {
    final response = expectStatus(await readerApi.get('ui_settings/'), 200);
    final permissions = response.object['permissions']! as List<Object?>;

    expect(permissions, contains('view_document'));
    expect(permissions, isNot(contains('change_document')));
  });
}
