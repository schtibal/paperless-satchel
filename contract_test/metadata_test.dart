@Tags(['contract'])
library;

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

/// What the app keeps for use offline.
void main() {
  Future<List<Map<String, Object?>>> list(
    String path,
    Map<String, String> query,
  ) async => expectStatus(await readerApi.get(path, query), 200).results;

  Iterable<Object?> names(List<Map<String, Object?>> results) =>
      results.map((result) => result['name']);

  group('document types', () {
    test('can be asked for by ID, without others', () async {
      final all = await list('document_types/', {});
      final invoice = all.firstWhere((type) => type['name'] == 'Invoice');
      final letter = all.firstWhere((type) => type['name'] == 'Letter');

      expect(
        names(
          await list('document_types/', {
            'id__in': '${invoice['id']},${letter['id']},99999',
          }),
        ),
        unorderedEquals(['Invoice', 'Letter']),
      );
    });

    test('are all there with an empty list of IDs', () async {
      expect(
        await list('document_types/', {'id__in': ''}),
        hasLength((await list('document_types/', {})).length),
      );
    });

    test('have a name and a number of documents', () async {
      final type = (await list('document_types/', {})).first;

      expect(type['name'], isA<String>());
      expect(type['document_count'], isA<int>());
    });
  });

  test('a document has what the app asks for, and no more', () async {
    const fields = [
      'id',
      'title',
      'created',
      'modified',
      'added',
      'correspondent',
      'document_type',
      'tags',
    ];
    final document = (await list('documents/', {
      'title__iexact': 'Electricity bill January',
      'fields': fields.join(','),
    })).single;

    expect(document.keys, unorderedEquals(fields));
    expect(DateTime.parse(document['added']! as String), isA<DateTime>());
    expect(document['correspondent'], isA<int>());
    expect(document['document_type'], isA<int>());
    expect(document['tags'], everyElement(isA<int>()));
  });

  test(
    'documents in the order of the browser are by when they were added',
    () async {
      final documents = await list('documents/', {
        'ordering': '-added,-id',
        'fields': 'id,added',
        'page_size': '100',
      });
      final keys = [
        for (final document in documents)
          (
            DateTime.parse(document['added']! as String),
            document['id']! as int,
          ),
      ];

      for (var i = 1; i < keys.length; i++) {
        final (added, id) = keys[i];
        final (before, beforeId) = keys[i - 1];
        expect(
          added.isBefore(before) || (added == before && id < beforeId),
          isTrue,
        );
      }
    },
  );
}
