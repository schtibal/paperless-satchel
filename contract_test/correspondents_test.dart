@Tags(['contract'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/correspondents/data/correspondents_repository.dart';
import 'package:paperless_satchel/features/correspondents/domain/arrange.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

const _northwind = 'Northwind Energy';
const _clinic = 'Harbour Clinic';
const _cafe = 'Café Müller & Söhne';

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

  CorrespondentsRepository repositoryOf(PaperlessApi api) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    return CorrespondentsRepository(
      client: clientOf(api, database),
      database: database,
    );
  }

  Future<List<Map<String, Object?>>> list(String ordering) async {
    final response = expectStatus(
      await readerApi.get('correspondents/', {
        'ordering': ordering,
        'last_correspondence': 'true',
      }),
      200,
    );
    return response.results;
  }

  test('have the number of documents and the date of the last one', () async {
    expect(
      [
        for (final item in await list('name'))
          (item['name'], item['document_count'], item['last_correspondence']),
      ],
      unorderedEquals([
        (_northwind, 3, '2026-02-15'),
        (_clinic, 2, '2025-11-20'),
        (_cafe, 1, '2026-03-08'),
      ]),
    );
  });

  for (final (ordering, names) in [
    ('name', [_cafe, _clinic, _northwind]),
    ('-name', [_northwind, _clinic, _cafe]),
    ('document_count,name', [_cafe, _clinic, _northwind]),
    ('-document_count,name', [_northwind, _clinic, _cafe]),
    ('last_correspondence,name', [_clinic, _northwind, _cafe]),
    ('-last_correspondence,name', [_cafe, _northwind, _clinic]),
  ]) {
    test('can be in the order $ordering', () async {
      expect([for (final item in await list(ordering)) item['name']], names);
    });
  }

  for (final key in CorrespondentSortKey.values) {
    for (final descending in [false, true]) {
      final sort = CorrespondentSort(key: key, descending: descending);

      test('are read in the order ${sort.props}', () async {
        final updates = await repositoryOf(readerApi)
            .fetch(firstCount: 20, sort: sort)
            .toList();
        expect(updates.single.all, hasLength(3));
        expect(
          [for (final item in updates.single.arrived) item.name],
          [
            for (final item in arrange(updates.single.arrived, sort: sort))
              item.name,
          ],
        );
      });
    }
  }

  test('are found without diacritics, which the server does not do', () async {
    final updates = await repositoryOf(readerApi)
        .fetch(firstCount: 20, sort: const CorrespondentSort())
        .toList();
    final found = arrange(
      updates.single.arrived,
      filter: const CorrespondentFilter(name: 'cafe muller'),
    );
    expect(found.single.name, _cafe);

    final response = await readerApi.get('correspondents/', {
      'name__icontains': 'cafe muller',
    });
    expect(expectStatus(response, 200).results, isEmpty);
  });

  test('of several pages are all read, also without documents', () async {
    final created = <int>[];
    addTearDown(() async {
      for (final id in created) {
        await adminApi.delete('correspondents/$id/');
      }
    });
    // Left to the admin, so that the reader does not see them.
    for (var number = 0; number < 260; number++) {
      final response = await adminApi.post('correspondents/', {
        'name': 'Contract ${number % 2 == 0 ? 'É' : 'e'} $number',
        'matching_algorithm': 0,
      });
      created.add(expectStatus(response, 201).object['id']! as int);
    }
    final repository = repositoryOf(adminApi);
    final updates = await repository
        .fetch(
          firstCount: 30,
          sort: const CorrespondentSort(key: CorrespondentSortKey.lastDocument),
        )
        .toList();

    expect(updates.length, greaterThanOrEqualTo(3));
    expect(updates.last.all, containsAll(created));
    final cached = await repository.cached();
    expect(cached.complete, isTrue);
    expect(
      cached.items,
      contains(
        Correspondent(
          id: created.first,
          name: 'Contract É 0',
          documentCount: 0,
        ),
      ),
    );
  });

  test('lead to their documents only', () async {
    final items = await list('name');
    final energy = items.firstWhere((item) => item['name'] == _northwind);
    final page = await DocumentsRepository(clientOf(readerApi))
        .page(1, correspondentId: energy['id']! as int);
    expect(page.count, 3);
    for (final document in page.items) {
      expect(document.correspondentId, energy['id']);
    }
  });
}
