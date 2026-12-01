import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';

import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient fake;
  late ProviderContainer container;

  setUp(() {
    fake = FakeHttpClient();
    container = ProviderContainer(
      overrides: [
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

  test('is the first page of the account', () async {
    fake.answer = (_) => answer(
      200,
      '{"count":1,"next":null,"results":'
      '[{"id":7,"title":"Bill","created":"2026-01-15",'
      '"modified":"2026-11-30T13:04:09.798525Z",'
      '"correspondent":null,"tags":[]}]}',
    );
    container.listen(
      documentsNotifierProvider(const DocumentsQuery('a')),
      (_, _) {},
    );
    final page = await container.read(
      documentsNotifierProvider(const DocumentsQuery('a')).future,
    );

    expect(page.documents.single.title, 'Bill');
    final url = fake.requests.single.url;
    expect(url.path, '/a/api/documents/');
    expect(url.queryParameters['page'], '1');
    expect(url.queryParameters, isNot(contains('correspondent__id')));
  });

  test('can be those of a correspondent', () async {
    fake.answer = (_) => answer(200, '{"count":0,"next":null,"results":[]}');
    const query = DocumentsQuery('a', correspondentId: 3);
    container.listen(documentsNotifierProvider(query), (_, _) {});
    await container.read(documentsNotifierProvider(query).future);
    final parameters = fake.requests.single.url.queryParameters;
    expect(parameters['correspondent__id'], '3');
    expect(parameters['page'], '1');
  });

  test('does not try again by itself', () async {
    fake.answer = (_) => answer(500, '{}');
    container.listen(
      documentsNotifierProvider(const DocumentsQuery('a')),
      (_, _) {},
    );
    await expectLater(
      container.read(
        documentsNotifierProvider(const DocumentsQuery('a')).future,
      ),
      throwsA(isA<ServerErrorException>()),
    );
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(fake.requests, hasLength(1));
  });

  test('is cancelled when nobody looks any more', () async {
    fake.answer = (_) => Completer<http.StreamedResponse>().future;
    final looking = container.listen(
      documentsNotifierProvider(const DocumentsQuery('a')),
      (_, _) {},
    );
    await pumpEventQueue();
    expect(fake.requests, hasLength(1));
    looking.close();
    await pumpEventQueue();
    expect(fake.aborted, 1);
  });
}
