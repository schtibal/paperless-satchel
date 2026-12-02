import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';

import '../../../support/fake_documents_server.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/recording_client.dart';

void main() {
  late FakeHttpClient fake;
  late DocumentsRepository repository;

  setUp(() {
    fake = FakeHttpClient();
    repository = DocumentsRepository(
      ApiClient(
        serverUrl: Uri.parse('https://docs.example.com'),
        httpClient: fake,
        token: 'token',
      ),
    );
  });

  void answerWith(String document) =>
      fake.answer = (_) =>
          answer(200, '{"count":1,"next":null,"results":[$document]}');

  test('reads a page, and asks only for what it needs', () async {
    answerWith(
      '{"id":7,"title":"Bill","created":"2026-01-15",'
      '"modified":"2026-11-30T14:04:09.798525+01:00",'
      '"added":"2026-11-30T14:00:00+01:00",'
      '"correspondent":3,"document_type":4,"tags":[5,6]}',
    );
    final page = await repository.page(2, pageSize: 25);

    expect(page.items, [
      DocumentSummary(
        id: 7,
        title: 'Bill',
        created: DateTime(2026, 1, 15),
        modified: DateTime.utc(2026, 11, 30, 13, 4, 9, 798, 525),
        added: DateTime.utc(2026, 11, 30, 13),
        correspondentId: 3,
        documentTypeId: 4,
        tagIds: const [5, 6],
      ),
    ]);
    final url = fake.requests.single.url;
    expect(url.path, '/api/documents/');
    expect(url.queryParameters['page'], '2');
    expect(url.queryParameters['page_size'], '25');
    // The ID is for those that were added at the same time.
    expect(url.queryParameters['ordering'], '-added,-id');
    expect(url.queryParameters['fields']!.split(','), {
      'id',
      'title',
      'created',
      'modified',
      'added',
      'correspondent',
      'document_type',
      'tags',
    });
  });

  test('a document can be without correspondent and tags', () async {
    answerWith(
      '{"id":7,"title":"Bill","created":"2026-01-15",'
      '"modified":"2026-11-30T13:04:09Z","added":"2026-11-30T13:04:09Z",'
      '"correspondent":null,"document_type":null,"tags":[]}',
    );
    final document = (await repository.page(1)).items.single;
    expect(document.correspondentId, isNull);
    expect(document.tagIds, isEmpty);
  });

  for (final document in [
    '{"id":7,"title":"Bill","modified":"2026-11-30T13:04:09Z"}',
    '{"id":7,"title":"Bill","created":"2026-01-15"}',
    '{"id":7,"title":"Bill","created":"2026-01-15","modified":"soon"}',
    '{"id":7,"title":null,"created":"2026-01-15","modified":"2026-11-30T13:04:09Z"}',
    '{"id":"7","title":"Bill","created":"2026-01-15","modified":"2026-11-30T13:04:09Z"}',
    '{"id":7,"title":"Bill","created":"soon","modified":"2026-11-30T13:04:09Z"}',
    '{"id":7,"title":"Bill","created":"2026-01-15","modified":"2026-11-30T13:04:09Z","correspondent":"x","tags":[]}',
    '{"id":7,"title":"Bill","created":"2026-01-15","modified":"2026-11-30T13:04:09Z","tags":["x"]}',
  ]) {
    test('$document is an unexpected answer', () async {
      answerWith(document);
      await expectLater(
        repository.page(1),
        throwsA(isA<UnexpectedAnswerException>()),
      );
    });
  }

  test('the text of a document does not hold its title', () {
    final document = DocumentSummary(
      id: 7,
      title: 'Private',
      created: DateTime(2026),
      modified: DateTime.utc(2026),
      added: DateTime.utc(2026),
    );
    expect('$document', isNot(contains('Private')));
    expect(document.copyWith(title: 'x').title, 'x');
    expect(document.copyWith(title: 'x').id, 7);
  });

  group('saved', () {
    late FakeDocumentsServer server;
    late AccountDatabase database;

    setUp(() {
      database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
      addTearDown(database.close);
      // Document 4 has tags 15 and 5.
      server = FakeDocumentsServer([
        for (final document in manyDocuments(6))
          document.id == 4
              ? document.copyWith(tagIds: [15, 5], documentTypeId: 2)
              : document,
      ]);
      repository = DocumentsRepository(
        recordingClient(server.http, database),
        database: database,
      );
    });

    const all = DocumentsQuery('a');

    Future<List<int>> savedIds(DocumentsQuery query) async => [
      for (final document in await repository.saved(query)) document.id,
    ];

    test('there are none at first', () async {
      expect(await repository.saved(all), isEmpty);
    });

    test('are those that were retrieved, in the order of the server', () async {
      final page = await repository.page(1, pageSize: 6);

      expect(await repository.saved(all), page.items);
    });

    test('of a correspondent or a tag, only theirs', () async {
      await repository.page(1, pageSize: 6);

      expect(await savedIds(const DocumentsQuery('a', correspondentId: 3)), [
        2,
        4,
        6,
      ]);
      expect(await savedIds(const DocumentsQuery('a', tagId: 5)), [3, 4, 6]);
      expect(await savedIds(const DocumentsQuery('a', tagId: 15)), [4]);
    });

    test('of a search, none', () async {
      await repository.page(1, pageSize: 6);

      expect(
        await repository.saved(const DocumentsQuery('a', text: 'x')),
        isEmpty,
      );
    });

    test('not one that lacks what is shown', () async {
      await database
          .into(database.savedDocuments)
          .insert(
            SavedDocumentsCompanion.insert(
              id: const Value(9),
              title: const Value('Only a title'),
              retrieved: 0,
            ),
          );

      expect(await repository.saved(all), isEmpty);
    });

    test('none without a database, or when it fails', () async {
      await repository.page(1, pageSize: 6);
      await database.close();

      expect(await repository.saved(all), isEmpty);
      expect(
        await DocumentsRepository(recordingClient(server.http, database))
            .saved(all),
        isEmpty,
      );
    });
  });
}
