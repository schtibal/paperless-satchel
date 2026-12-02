import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient fake;
  late ProviderContainer container;
  late List<DocumentSummary> documents;
  late int listRequests;
  late AccountDatabase database;
  Exception? error;

  DocumentSummary document(int id, {int? correspondent, List<int>? tags}) =>
      fakeDocuments.last.copyWith(
        id: id,
        correspondentId: correspondent,
        tagIds: tags,
      );

  FutureOr<http.StreamedResponse> answerNames(http.BaseRequest request) =>
      request.url.path.endsWith('/tags/')
      ? answer(
          200,
          '{"count":1,"next":null,"results":'
          '[{"id":5,"name":"Tax","color":"#e31a1c"}]}',
        )
      : answer(
          200,
          '{"count":1,"next":null,"results":[{"id":3,"name":"Northwind"}]}',
        );

  Future<Map<int, String?>> correspondents() {
    container.listen(
      correspondentNamesProvider(const DocumentsQuery('a')),
      (_, _) {},
    );
    return container.read(
      correspondentNamesProvider(const DocumentsQuery('a')).future,
    );
  }

  Future<Map<int, DocumentTag?>> tags() {
    container.listen(
      documentTagsProvider(const DocumentsQuery('a')),
      (_, _) {},
    );
    return container.read(
      documentTagsProvider(const DocumentsQuery('a')).future,
    );
  }

  Set<String> ids(String kind) => {
    for (final request in fake.requests)
      if (request.url.path.endsWith('/$kind/'))
        ...request.url.queryParameters['id__in']!.split(','),
  };

  setUp(() {
    fake = FakeHttpClient()..answer = answerNames;
    listRequests = 0;
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    error = null;
    documents = [
      document(1, correspondent: 3, tags: [5, 6]),
      document(2, tags: [5]),
      document(3, correspondent: 3),
      document(4, correspondent: 4),
    ];
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        documentsOverride(() {
          listRequests++;
          if (error case final error?) throw error;
          return documents;
        }),
        accountDatabaseProvider.overrideWith((ref, id) async => database),
        apiClientProvider.overrideWith(
          (ref, id) async => ApiClient(
            serverUrl: Uri.parse('https://docs.example.com/$id'),
            httpClient: fake,
            token: 'token',
          ),
        ),
      ],
    );
    addTearDown(container.dispose);
  });

  test('are those of the documents, each asked for once', () async {
    expect(await correspondents(), {3: 'Northwind', 4: null});
    expect(await tags(), {
      5: const DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C),
      6: null,
    });
    expect(ids('correspondents'), {'3', '4'});
    expect(ids('tags'), {'5', '6'});
    expect(fake.requests, hasLength(2));
    expect(fake.requests.first.url.path, startsWith('/a/api/'));
    expect(listRequests, 1);
  });

  test('need no request when documents have none', () async {
    documents = [document(1)];
    expect(await correspondents(), isEmpty);
    expect(await tags(), isEmpty);
    expect(fake.requests, isEmpty);
  });

  group('with more documents,', () {
    void show(List<DocumentSummary> more) {
      final notifier = container.read(
        documentsNotifierProvider(const DocumentsQuery('a')).notifier,
      ) as FakeDocuments;
      notifier.show(documents = [...documents, ...more]);
    }

    Map<int, String?> correspondentsNow() => container
        .read(correspondentNamesProvider(const DocumentsQuery('a')))
        .requireValue;

    Map<int, DocumentTag?> tagsNow() => container
        .read(documentTagsProvider(const DocumentsQuery('a')))
        .requireValue;

    /// As the server does: those that are asked for, if it has them.
    http.StreamedResponse named(http.BaseRequest request) {
      final ids = request.url.queryParameters['id__in']!.split(',');
      return answer(
        200,
        '{"count":1,"next":null,"results":['
        '${ids.map((id) => '{"id":$id,"name":"Name $id","color":"#000000"}').join(',')}'
        ']}',
      );
    }

    setUp(() => fake.answer = named);

    test('only those that are new are asked for', () async {
      await (correspondents(), tags()).wait;
      fake.requests.clear();
      show([
        document(5, correspondent: 4, tags: [5]),
        document(6, correspondent: 7, tags: [6, 8]),
      ]);
      await pumpEventQueue();
      expect(ids('correspondents'), {'7'});
      expect(ids('tags'), {'8'});
      expect(correspondentsNow(), {3: 'Name 3', 4: 'Name 4', 7: 'Name 7'});
      expect(tagsNow().keys, {5, 6, 8});
    });

    test('nothing is asked for when none is new', () async {
      await (correspondents(), tags()).wait;
      fake.requests.clear();
      show([
        document(5, correspondent: 4, tags: [5]),
      ]);
      await pumpEventQueue();
      expect(fake.requests, isEmpty);
    });

    test('hidden ones are not asked for again', () async {
      fake.answer = answerNames;
      await (correspondents(), tags()).wait;
      fake.requests.clear();
      show([
        document(5, correspondent: 4, tags: [6]),
      ]);
      await pumpEventQueue();
      expect(fake.requests, isEmpty);
    });

    test('those on the way are not asked for again', () async {
      await correspondents();
      fake.requests.clear();
      final answered = Completer<void>();
      fake.answer = (request) async {
        await answered.future;
        return named(request);
      };
      show([document(5, correspondent: 7)]);
      await pumpEventQueue();
      show([document(6, correspondent: 7), document(7, correspondent: 8)]);
      await pumpEventQueue();
      expect(ids('correspondents'), {'7'});
      expect(correspondentsNow().keys, {3, 4});
      answered.complete();
      await pumpEventQueue();
      expect(fake.requests, hasLength(2));
      expect(ids('correspondents'), {'7', '8'});
      expect(correspondentsNow().keys, {3, 4, 7, 8});
    });

    test('a failure leaves out its own, and is not tried again', () async {
      await correspondents();
      fake.answer = (_) => answer(500, '');
      show([document(5, correspondent: 7)]);
      await pumpEventQueue();
      expect(correspondentsNow(), {3: 'Name 3', 4: 'Name 4', 7: null});
      fake
        ..answer = named
        ..requests.clear();
      show([document(6, correspondent: 8), document(7, correspondent: 7)]);
      await pumpEventQueue();
      expect(ids('correspondents'), {'8'});
      expect(correspondentsNow()[8], 'Name 8');
    });

    test(
      'those that failed for lack of a connection are asked again',
      () async {
        await correspondents();
        fake.answer = (_) => throw const SocketException('offline');
        show([document(5, correspondent: 7)]);
        await pumpEventQueue();
        expect(correspondentsNow()[7], isNull);
        fake
          ..answer = named
          ..requests.clear();
        show([document(6, correspondent: 8)]);
        await pumpEventQueue();
        expect(ids('correspondents'), {'7', '8'});
        expect(correspondentsNow()[7], 'Name 7');
      },
    );

    test('those of earlier ones stay when the list is loaded again', () async {
      await correspondents();
      fake.requests.clear();
      error = const NoConnectionException();
      container.invalidate(
        documentsNotifierProvider(const DocumentsQuery('a')),
      );
      await pumpEventQueue();
      expect(correspondentsNow().keys, {3, 4});
      error = null;
      documents = [
        document(1, correspondent: 3),
        document(9, correspondent: 9),
      ];
      container.invalidate(
        documentsNotifierProvider(const DocumentsQuery('a')),
      );
      await pumpEventQueue();
      expect(ids('correspondents'), {'9'});
      expect(correspondentsNow().keys, {3, 4, 9});
    });
  });
  test('one kind can fail alone, and is not tried again', () async {
    fake.answer = (request) => request.url.path.endsWith('/tags/')
        ? answer(403, '{}')
        : answerNames(request);
    expect(await correspondents(), {3: 'Northwind', 4: null});
    expect(await tags(), {5: null, 6: null});
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(fake.requests, hasLength(2));
  });

  test('are cancelled when nobody looks any more', () async {
    fake.answer = (_) => Completer<http.StreamedResponse>().future;
    final looking = container.listen(
      documentTagsProvider(const DocumentsQuery('b')),
      (_, _) {},
    );
    await pumpEventQueue();
    final before = fake.aborted;
    looking.close();
    await pumpEventQueue();
    expect(fake.aborted, before + 1);
  });

  group('correspondents on the device', () {
    Future<void> save(Map<int, String> names) async {
      for (final MapEntry(key: id, value: name) in names.entries) {
        await database
            .into(database.correspondents)
            .insert(
              CorrespondentsCompanion.insert(
                id: Value(id),
                name: name,
                documentCount: 1,
                retrieved: 0,
              ),
            );
      }
    }

    /// Each that the provider has, in order.
    List<Map<int, String?>> follow() {
      final values = <Map<int, String?>>[];
      container.listen(correspondentNamesProvider(const DocumentsQuery('a')), (
        _,
        state,
      ) {
        if (state.value case final names? when !state.isLoading) {
          values.add(names);
        }
      });
      return values;
    }

    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 50));

    test('come first, if all are there, then those on the server', () async {
      await save({3: 'Old', 4: 'Hidden now', 9: 'Other'});
      final answered = Completer<void>();
      fake.answer = (request) async {
        await answered.future;
        return answerNames(request);
      };
      final values = follow();
      await settle();
      expect(values, [
        {3: 'Old', 4: 'Hidden now'},
      ]);
      answered.complete();
      await settle();
      expect(values.last, {3: 'Northwind', 4: null});
      expect(ids('correspondents'), {'3', '4'});
    });

    test('wait for the server, if one is missing', () async {
      await save({3: 'Old'});
      final values = follow();
      await settle();
      expect(values, [
        {3: 'Northwind', 4: null},
      ]);
    });

    test('are what there is when the server fails', () async {
      await save({3: 'Old'});
      fake.answer = (_) => answer(500, '');
      final values = follow();
      await settle();
      expect(values, [
        {3: 'Old', 4: null},
      ]);
    });

    test('stay when the server fails', () async {
      await save({3: 'Old', 4: 'Four'});
      fake.answer = (_) => answer(500, '');
      final values = follow();
      await settle();
      expect(values, [
        {3: 'Old', 4: 'Four'},
      ]);
      expect(
        container
            .read(correspondentNamesProvider(const DocumentsQuery('a')))
            .hasError,
        isFalse,
      );
    });

    test('of tags come first too', () async {
      await database
          .into(database.knownTags)
          .insert(
            KnownTagsCompanion.insert(
              id: const Value(5),
              name: 'Saved',
              retrieved: 0,
            ),
          );
      await database
          .into(database.knownTags)
          .insert(
            KnownTagsCompanion.insert(
              id: const Value(6),
              name: 'Six',
              retrieved: 0,
            ),
          );
      fake.answer = (_) => throw const SocketException('offline');

      expect(await tags(), {
        5: const DocumentTag(id: 5, name: 'Saved'),
        6: const DocumentTag(id: 6, name: 'Six'),
      });
    });

    test('are not needed', () async {
      await database.close();
      expect(await correspondents(), {3: 'Northwind', 4: null});
    });

    test('have the name of one, without a request', () async {
      await save({3: 'Old'});
      const key = (accountId: 'a', correspondentId: 3);
      container.listen(correspondentNameProvider(key), (_, _) {});
      expect(
        await container.read(correspondentNameProvider(key).future),
        'Old',
      );
      expect(fake.requests, isEmpty);
    });
  });

  test('the name of one that is not on the device is requested', () async {
    const key = (accountId: 'a', correspondentId: 3);
    container.listen(correspondentNameProvider(key), (_, _) {});
    expect(
      await container.read(correspondentNameProvider(key).future),
      'Northwind',
    );
    expect(ids('correspondents'), {'3'});
    expect(listRequests, 0);
  });

  test('one that is hidden has no name', () async {
    const key = (accountId: 'a', correspondentId: 44);
    container.listen(correspondentNameProvider(key), (_, _) {});
    expect(await container.read(correspondentNameProvider(key).future), isNull);
  });

  test('the name of a tag is requested', () async {
    const key = (accountId: 'a', tagId: 5);
    container.listen(tagNameProvider(key), (_, _) {});
    expect(await container.read(tagNameProvider(key).future), 'Tax');
  });
}
