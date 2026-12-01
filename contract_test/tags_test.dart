@Tags(['contract'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/tags/data/tags_repository.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

void main() {
  final httpClient = createHttpClient();
  tearDownAll(httpClient.close);

  ApiClient clientOf(PaperlessApi api) =>
      ApiClient(serverUrl: serverUrl, httpClient: httpClient, token: api.token);

  TagsRepository repositoryOf(PaperlessApi api) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    return TagsRepository(client: clientOf(api), database: database);
  }

  test('have the number of documents that their filter finds', () async {
    final repository = repositoryOf(readerApi);
    final tags = (await repository.fetch().single).arrived;
    expect(tags, isNotEmpty);
    expect(tags.any((tag) => tag.documentCount! > 0), isTrue);
    final documents = DocumentsRepository(clientOf(readerApi));
    for (final tag in tags) {
      final page = await documents.page(1, tagId: tag.id);
      expect(tag.documentCount, page.count, reason: tag.name);
    }
    expect((await repository.cached()).items, unorderedEquals(tags));
  });

  test('one below another is in the list once', () async {
    final created = <int>[];
    addTearDown(() async {
      for (final id in created.reversed) {
        await adminApi.delete('tags/$id/');
      }
    });
    Future<int> create(String name, [int? parent]) async {
      final response = await adminApi.post('tags/', {
        'name': name,
        'matching_algorithm': 0,
        'parent': ?parent,
      });
      final id = expectStatus(response, 201).object['id']! as int;
      created.add(id);
      return id;
    }

    final parent = await create('Contract parent');
    final child = await create('Contract child', parent);

    final repository = repositoryOf(adminApi);
    final update = await repository.fetch().last;
    for (final id in [parent, child]) {
      expect(update.arrived.where((tag) => tag.id == id), hasLength(1));
      expect(update.all, contains(id));
    }
    expect((await repository.cached()).complete, isTrue);
  });

  test('a user sees the number of documents that they may see', () async {
    final tags = (await repositoryOf(readerApi).fetch().single).arrived;
    final response = expectStatus(await readerApi.get('tags/'), 200);
    expect(
      {for (final tag in tags) tag.id: tag.documentCount},
      {for (final tag in response.results) tag['id']: tag['document_count']},
    );
  });
}
