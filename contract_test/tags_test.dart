@Tags(['contract'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/tags/data/tags_repository.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

/// Reads only. Tests that create tags are in search_test.dart, one after another:
/// files run at the same time, and tags of one would be in the lists of another.
void main() {
  final httpClient = createHttpClient();
  tearDownAll(httpClient.close);

  /// Saves what it receives in [database], as the app does.
  ApiClient clientOf(PaperlessApi api, [AccountDatabase? database]) =>
      ApiClient(
        serverUrl: serverUrl,
        httpClient: httpClient,
        token: api.token,
        onAnswer: database == null
            ? null
            : AnswerRecorder(Future.value(database)).record,
      );

  TagsRepository repositoryOf(PaperlessApi api) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    return TagsRepository(client: clientOf(api, database), database: database);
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

  test('a user sees the number of documents that they may see', () async {
    final tags = (await repositoryOf(readerApi).fetch().single).arrived;
    final response = expectStatus(await readerApi.get('tags/'), 200);
    expect(
      {for (final tag in tags) tag.id: tag.documentCount},
      {for (final tag in response.results) tag['id']: tag['document_count']},
    );
  });
}
