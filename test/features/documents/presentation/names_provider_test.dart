import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient fake;
  late ProviderContainer container;
  late List<DocumentSummary> documents;
  late int listRequests;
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

  Future<Map<int, String>> correspondents() {
    container.listen(correspondentNamesProvider('a'), (_, _) {});
    return container.read(correspondentNamesProvider('a').future);
  }

  Future<Map<int, DocumentTag>> tags() {
    container.listen(documentTagsProvider('a'), (_, _) {});
    return container.read(documentTagsProvider('a').future);
  }

  Set<String> ids(String kind) => {
    for (final request in fake.requests)
      if (request.url.path.endsWith('/$kind/'))
        ...request.url.queryParameters['id__in']!.split(','),
  };

  setUp(() {
    fake = FakeHttpClient()..answer = answerNames;
    listRequests = 0;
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
    expect(await correspondents(), {3: 'Northwind'});
    expect(await tags(), {
      5: const DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C),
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

  test('are asked for again with the documents', () async {
    await (correspondents(), tags()).wait;
    documents = [
      document(1, correspondent: 7, tags: [8]),
    ];
    fake.requests.clear();
    container.invalidate(documentsProvider('a'));
    await (correspondents(), tags()).wait;
    expect(ids('correspondents'), {'7'});
    expect(ids('tags'), {'8'});
  });

  test('one kind can fail alone, and is not tried again', () async {
    fake.answer = (request) => request.url.path.endsWith('/tags/')
        ? answer(403, '{}')
        : answerNames(request);
    expect(await correspondents(), {3: 'Northwind'});
    await expectLater(tags(), throwsA(isA<NoPermissionException>()));
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(fake.requests, hasLength(2));
  });

  test('fail with the documents', () async {
    await correspondents();
    error = const NoConnectionException();
    container.invalidate(documentsProvider('a'));
    await expectLater(correspondents(), throwsA(isA<NoConnectionException>()));
  });

  test('are cancelled when nobody looks any more', () async {
    fake.answer = (_) => Completer<http.StreamedResponse>().future;
    final looking = container.listen(documentTagsProvider('b'), (_, _) {});
    await pumpEventQueue();
    final before = fake.aborted;
    looking.close();
    await pumpEventQueue();
    expect(fake.aborted, before + 1);
  });
}
