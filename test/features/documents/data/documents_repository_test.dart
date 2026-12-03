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
      'storage_path',
      'owner',
      'is_shared_by_requester',
      'archive_serial_number',
      'page_count',
      'notes',
      'custom_fields',
    });
  });

  test('reads the fields that views can show', () async {
    answerWith(
      '{"id":7,"title":"Bill","created":"2026-01-15",'
      '"modified":"2026-11-30T13:04:09Z","added":"2026-11-30T13:04:09Z",'
      '"correspondent":null,"document_type":null,"tags":[],'
      '"storage_path":2,"owner":3,"is_shared_by_requester":true,'
      '"archive_serial_number":42,"page_count":5,'
      '"notes":[{"id":1,"note":"x"}],'
      '"custom_fields":[{"field":4,"value":"Text"},{"field":5,"value":null}]}',
    );
    final document = (await repository.page(1)).items.single;
    expect(document.storagePathId, 2);
    expect(document.ownerId, 3);
    expect(document.shared, isTrue);
    expect(document.asn, 42);
    expect(document.pageCount, 5);
    expect(document.noteCount, 1);
    expect(document.customFields, const [
      CustomFieldValue(4, 'Text'),
      CustomFieldValue(5, null),
    ]);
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

    test('have the fields that views can show', () async {
      server.documents = [
        server.documents.first.copyWith(
          storagePathId: 2,
          ownerId: 3,
          shared: false,
          asn: 42,
          pageCount: 5,
          noteCount: 2,
          customFields: const [CustomFieldValue(4, 12.5)],
        ),
      ];
      final page = await repository.page(1, pageSize: 6);

      expect(await repository.saved(all), page.items);
      expect(page.items.single.customFields, const [CustomFieldValue(4, 12.5)]);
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

    group('of a saved view', () {
      const view = DocumentsQuery('a', viewId: 12);

      Future<void> addView(int id) => database
          .into(database.savedViews)
          .insert(
            SavedViewsCompanion.insert(
              id: Value(id),
              position: 0,
              definition: '{}',
              retrieved: 0,
            ),
          );

      Future<String?> keptOf(int id) async => (await (database.select(
        database.savedViews,
      )..where((row) => row.id.equals(id))).getSingle()).documents;

      setUp(() async {
        await repository.page(1, pageSize: 6);
        await addView(12);
      });

      test('none before its documents were kept', () async {
        expect(await repository.saved(view), isEmpty);
      });

      test('are those that were kept, in its order', () async {
        await repository.keepOfView(12, [5, 2, 6], start: 0, last: false);
        expect(await savedIds(view), [5, 2, 6]);
        expect(await keptOf(12), ',5,2,6,');
      });

      test('a later page goes after those before it', () async {
        await repository.keepOfView(12, [5, 2], start: 0, last: false);
        await repository.keepOfView(12, [6, 1], start: 2, last: true);
        expect(await savedIds(view), [5, 2, 6, 1]);
      });

      test('the first page again keeps those after it', () async {
        await repository.keepOfView(12, [5, 2, 6, 1], start: 0, last: true);
        await repository.keepOfView(12, [3, 5], start: 0, last: false);
        expect(await keptOf(12), ',3,5,6,1,');
      });

      test('the last page removes those after it', () async {
        await repository.keepOfView(12, [5, 2, 6, 1], start: 0, last: false);
        await repository.keepOfView(12, [2], start: 0, last: true);
        expect(await keptOf(12), ',2,');
      });

      test('an empty last page keeps none', () async {
        await repository.keepOfView(12, [5, 2], start: 0, last: false);
        await repository.keepOfView(12, [], start: 0, last: true);
        expect(await savedIds(view), isEmpty);
      });

      test('leaves out documents that are not saved', () async {
        await repository.keepOfView(12, [5, 40, 2], start: 0, last: true);
        expect(await savedIds(view), [5, 2]);
      });

      test('another view has its own', () async {
        await addView(13);
        await repository.keepOfView(12, [5, 2], start: 0, last: true);
        await repository.keepOfView(13, [1], start: 0, last: true);
        expect(await savedIds(view), [5, 2]);
        expect(await savedIds(const DocumentsQuery('a', viewId: 13)), [1]);
      });

      test('nothing is kept for a view that is not saved', () async {
        await repository.keepOfView(30, [5], start: 0, last: true);
        expect(await savedIds(const DocumentsQuery('a', viewId: 30)), isEmpty);
      });

      test('none and no error when the database fails', () async {
        await database.close();
        await repository.keepOfView(12, [5], start: 0, last: true);
        expect(await repository.saved(view), isEmpty);
      });
    });
  });

  group('a page of a saved view', () {
    setUp(
      () =>
          fake.answer = (_) =>
              answer(200, '{"count":0,"next":null,"results":[]}'),
    );

    test('has its parameters and order', () async {
      await repository.page(
        3,
        filter: (
          parameters: {'tags__id__all': '4,5', 'is_in_inbox': '1'},
          ordering: '-created,-id',
        ),
      );
      final asked = fake.requests.single.url.queryParameters;
      expect(asked['tags__id__all'], '4,5');
      expect(asked['is_in_inbox'], '1');
      expect(asked['ordering'], '-created,-id');
      expect(asked['page'], '3');
      expect(asked['fields'], isNotNull);
    });

    test('without an order has the order of the server', () async {
      await repository.page(
        1,
        filter: (parameters: {'is_tagged': '0'}, ordering: null),
      );
      expect(
        fake.requests.single.url.queryParameters,
        isNot(contains('ordering')),
      );
    });
  });
}
