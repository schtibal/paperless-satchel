import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';

const _documentsQuery = {
  'page': '1',
  'page_size': '50',
  'fields': 'id,title',
  'ordering': '-added,-id',
};

final _start = DateTime.utc(2026, 3, 1, 12);

DateTime _at(int seconds) => _start.add(Duration(seconds: seconds));

int _micro(String moment) => DateTime.parse(moment).microsecondsSinceEpoch;

/// Added on day [day] of January, so that a higher one comes first.
String _added(int day) =>
    '2026-01-${day.toString().padLeft(2, '0')}T10:00:00.123456+01:00';

JsonObject _document(
  int id, {
  String title = 'Title',
  int? addedDay,
  String modified = '2026-02-01T08:00:00Z',
  int? correspondent,
  int? documentType,
  List<int> tags = const [],
}) => {
  'id': id,
  'title': title,
  'created': '2026-01-15',
  'added': _added(addedDay ?? id),
  'modified': modified,
  'correspondent': correspondent,
  'document_type': documentType,
  'tags': tags,
};

JsonObject _page(List<JsonObject> results, {bool next = false}) => {
  'count': results.length,
  'next': next ? 'https://docs.example.com/api/x/?page=9' : null,
  'previous': null,
  'results': results,
};

void main() {
  late AccountDatabase database;
  late List<(String, List<int>)> requested;
  late AnswerRecorder recorder;

  setUp(() {
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    requested = [];
    recorder = AnswerRecorder(
      Future.value(database),
      request: (path, ids) async => requested.add((path, ids)),
    );
  });

  Future<void> record(
    String path,
    JsonObject? json, {
    Map<String, String> query = const {},
    int at = 0,
  }) => recorder.record(
    ApiAnswer(path: path, query: query, sent: _at(at), json: json),
  );

  Future<void> documents(
    List<JsonObject> results, {
    Map<String, String> query = _documentsQuery,
    bool next = false,
    int at = 0,
  }) => record(
    'documents/',
    _page(results, next: next),
    query: query,
    at: at,
  );

  Future<Map<int, DocumentRow>> savedDocuments() async => {
    for (final row in await database.select(database.savedDocuments).get())
      row.id: row,
  };

  Future<Set<int>> savedIds() async => (await savedDocuments()).keys.toSet();

  group('documents', () {
    test('a page is saved with every field', () async {
      await documents([
        _document(
          1,
          title: 'Bill',
          addedDay: 16,
          modified: '2026-01-17T08:00:00.5Z',
          correspondent: 3,
          documentType: 4,
          tags: [5, 6],
        ),
      ]);

      final row = (await savedDocuments())[1]!;
      expect(row.title, 'Bill');
      expect(row.created, '2026-01-15');
      expect(row.added, _micro(_added(16)));
      expect(row.modified, _micro('2026-01-17T08:00:00.5Z'));
      expect(row.correspondent, 3);
      expect(row.documentType, 4);
      expect(row.tags, ',5,6,');
      expect(row.retrieved, _start.microsecondsSinceEpoch);
    });

    test('the fields that views can show are saved', () async {
      await documents([
        {
          ..._document(1),
          'storage_path': 2,
          'owner': 3,
          'is_shared_by_requester': true,
          'archive_serial_number': 42,
          'page_count': 5,
          'notes': [
            {'id': 1, 'note': 'x'},
            {'id': 2, 'note': 'y'},
          ],
          'custom_fields': [
            {'field': 4, 'value': 'Text'},
            {'field': 5, 'value': 12.5},
          ],
        },
        {..._document(2), 'is_shared_by_requester': false, 'notes': []},
      ]);

      final rows = await savedDocuments();
      final row = rows[1]!;
      expect(row.storagePath, 2);
      expect(row.owner, 3);
      expect(row.shared, 1);
      expect(row.asn, 42);
      expect(row.pageCount, 5);
      expect(row.notes, 2);
      expect(jsonDecode(row.customFields!), [
        {'field': 4, 'value': 'Text'},
        {'field': 5, 'value': 12.5},
      ]);
      expect(rows[2]!.shared, 0);
      expect(rows[2]!.notes, 0);
      expect(rows[2]!.customFields, isNull);
    });

    test('without tags, they are saved as empty', () async {
      await documents([_document(1)]);

      expect((await savedDocuments())[1]!.tags, ',');
    });

    test('a single one is saved from its own address', () async {
      await record('documents/7/', _document(7, title: 'One'));

      expect((await savedDocuments())[7]!.title, 'One');
    });

    test('an answer keeps the fields that it does not have', () async {
      await documents([
        _document(1, correspondent: 3, tags: [5]),
      ]);
      await documents([
        {'id': 1, 'title': 'New'},
      ], at: 1);

      final row = (await savedDocuments())[1]!;
      expect(row.title, 'New');
      expect(row.correspondent, 3);
      expect(row.tags, ',5,');
    });

    test('null in an answer is saved', () async {
      await documents([_document(1, correspondent: 3)]);
      await documents([_document(1)], at: 1);

      expect((await savedDocuments())[1]!.correspondent, isNull);
    });

    test('an answer to an earlier request does not replace it', () async {
      await documents([_document(1, title: 'Newer')], at: 10);
      await documents([_document(1, title: 'Older')], at: 5);

      expect((await savedDocuments())[1]!.title, 'Newer');
    });

    test('one that the server changed earlier does not replace it', () async {
      await documents([
        _document(1, title: 'Newer', modified: '2026-02-02T00:00:00Z'),
      ]);
      await documents([
        _document(1, title: 'Older', modified: '2026-02-01T00:00:00Z'),
      ], at: 5);

      expect((await savedDocuments())[1]!.title, 'Newer');
    });

    test(
      'records without an ID, and answers without a list, are ignored',
      () async {
        await documents([
          {'title': 'No ID'},
          _document(2),
        ]);
        await record('documents/', {'detail': 'odd'});

        expect(await savedIds(), {2});
      },
    );

    for (final (field, value) in [
      ('title', 7),
      ('created', 'soon'),
      ('added', 'soon'),
      ('modified', null),
      ('correspondent', '3'),
      ('tags', [1, 'x']),
      ('notes', 'many'),
      ('custom_fields', 'x'),
      ('archive_serial_number', '42'),
    ]) {
      test('one whose $field cannot be read is not saved', () async {
        await documents([
          {..._document(1), field: value},
          _document(2),
        ]);

        expect(await savedIds(), {2});
      });
    }

    test('other addresses are ignored', () async {
      await record('saved_views/', _page([_document(1)]));
      await record('documents/1/notes/', _page([_document(1)]));

      expect(await savedIds(), isEmpty);
    });

    test('"not found" at its own address removes it', () async {
      await documents([_document(1), _document(2)]);
      await record('documents/1/', null, at: 1);
      await record('documents/', null, at: 1);

      expect(await savedIds(), {2});
    });
  });

  group('a page of all documents removes those missing', () {
    // Saved: 11 first, 1 last.
    setUp(() => documents([for (var id = 11; id >= 1; id--) _document(id)]));

    Map<String, String> pageQuery(int page) => {
      ..._documentsQuery,
      'page': '$page',
    };

    test('the first, also before it', () async {
      await documents(
        [_document(10), _document(8)],
        query: pageQuery(1),
        next: true,
        at: 1,
      );

      expect(await savedIds(), {10, 8, 7, 6, 5, 4, 3, 2, 1});
    });

    test('one in the middle, only between its first and last', () async {
      await documents(
        [_document(6), _document(4)],
        query: pageQuery(2),
        next: true,
        at: 1,
      );

      expect(await savedIds(), {11, 10, 9, 8, 7, 6, 4, 3, 2, 1});
    });

    test('the last, also after it', () async {
      await documents([_document(2)], query: pageQuery(3), at: 1);

      expect(await savedIds(), {11, 10, 9, 8, 7, 6, 5, 4, 3, 2});
    });

    test('the only one, all others', () async {
      await documents([_document(5)], at: 1);

      expect(await savedIds(), {5});
    });

    test('an empty first page, all', () async {
      await documents([], at: 1);

      expect(await savedIds(), isEmpty);
    });

    test('not those saved after it was requested', () async {
      await documents([_document(9, title: 'Again')], at: 5);
      await documents([_document(10), _document(8)], next: true, at: 1);

      expect(await savedIds(), contains(9));
    });

    test('with documents added at the same moment, by ID', () async {
      await documents([
        _document(20, addedDay: 28),
        _document(21, addedDay: 28),
        _document(22, addedDay: 28),
      ]);
      await documents(
        [_document(22, addedDay: 28), _document(20, addedDay: 28)],
        next: true,
        at: 1,
      );

      expect(await savedIds(), containsAll([22, 20, 11]));
      expect(await savedIds(), isNot(contains(21)));
    });

    test('but not a filtered one', () async {
      await documents(
        [_document(10)],
        query: {..._documentsQuery, 'correspondent__id': '3'},
        at: 1,
      );
      await documents(
        [_document(10)],
        query: {..._documentsQuery, 'text': 'x'},
        at: 1,
      );

      expect(await savedIds(), hasLength(11));
    });

    test('nor one in another order', () async {
      await documents(
        [_document(10)],
        query: {..._documentsQuery, 'ordering': 'title'},
        at: 1,
      );

      expect(await savedIds(), hasLength(11));
    });
  });

  group('correspondents, tags and document types', () {
    test('are saved from a list', () async {
      await record(
        'correspondents/',
        _page([
          {
            'id': 3,
            'name': 'Acme',
            'document_count': 2,
            'last_correspondence': '2026-01-15T10:00:00+01:00',
          },
        ]),
      );
      await record(
        'tags/',
        _page([
          {'id': 5, 'name': 'Tax', 'color': '#a6cee3', 'document_count': 4},
          {'id': 6, 'name': 'Odd', 'color': 'red', 'document_count': 1},
        ]),
      );
      await record(
        'document_types/',
        _page([
          {'id': 4, 'name': 'Invoice', 'document_count': 7},
        ]),
      );

      final correspondent = await database
          .select(database.correspondents)
          .getSingle();
      expect(correspondent.name, 'Acme');
      expect(correspondent.documentCount, 2);
      expect(correspondent.lastDocument, '2026-01-15');
      expect(correspondent.retrieved, _start.microsecondsSinceEpoch);
      final tags = {
        for (final row in await database.select(database.knownTags).get())
          row.id: row,
      };
      expect(tags[5]!.name, 'Tax');
      expect(tags[5]!.color, 0xFFA6CEE3);
      expect(tags[5]!.documentCount, 4);
      expect(tags[6]!.color, isNull);
      final type = await database.select(database.documentTypes).getSingle();
      expect(type.name, 'Invoice');
      expect(type.documentCount, 7);
    });

    test('one is saved from its own address', () async {
      await record('tags/5/', {'id': 5, 'name': 'Tax', 'document_count': 1});

      expect(
        (await database.select(database.knownTags).getSingle()).name,
        'Tax',
      );
    });

    test('an answer keeps the fields that it does not have', () async {
      await record(
        'correspondents/',
        _page([
          {
            'id': 3,
            'name': 'Acme',
            'document_count': 2,
            'last_correspondence': '2026-01-15',
          },
        ]),
      );
      await record(
        'correspondents/',
        _page([
          {'id': 3, 'name': 'Acme Ltd', 'document_count': 3},
        ]),
        at: 1,
      );

      final row = await database.select(database.correspondents).getSingle();
      expect(row.name, 'Acme Ltd');
      expect(row.lastDocument, '2026-01-15');
    });

    test('one with a field that cannot be read is not saved', () async {
      await record(
        'correspondents/',
        _page([
          {
            'id': 3,
            'name': 'x',
            'document_count': 0,
            'last_correspondence': 'soon',
          },
          {'id': 4, 'name': null, 'document_count': 0},
        ]),
      );
      await record(
        'tags/',
        _page([
          {'id': 5, 'name': 'Tax', 'document_count': 'many'},
        ]),
      );

      expect(await database.select(database.correspondents).get(), isEmpty);
      expect(await database.select(database.knownTags).get(), isEmpty);
    });

    test('a new one without what a row needs is not saved', () async {
      await record(
        'correspondents/',
        _page([
          {'id': 3, 'name': 'No count'},
        ]),
      );
      await record(
        'tags/',
        _page([
          {'id': 5, 'color': '#a6cee3'},
        ]),
      );

      expect(await database.select(database.correspondents).get(), isEmpty);
      expect(await database.select(database.knownTags).get(), isEmpty);
    });

    test('an answer to an earlier request does not replace one', () async {
      await record(
        'tags/',
        _page([
          {'id': 5, 'name': 'Newer'},
        ]),
        at: 10,
      );
      await record(
        'tags/',
        _page([
          {'id': 5, 'name': 'Older'},
        ]),
        at: 5,
      );

      expect(
        (await database.select(database.knownTags).getSingle()).name,
        'Newer',
      );
    });

    group('requested by ID', () {
      setUp(
        () => record(
          'tags/',
          _page([
            for (final id in [1, 2, 3]) {'id': id, 'name': 'Tag $id'},
          ]),
        ),
      );

      Future<Set<int>> tagIds() async => {
        for (final row in await database.select(database.knownTags).get())
          row.id,
      };

      test('those left out are removed', () async {
        await record(
          'tags/',
          _page([
            {'id': 1, 'name': 'Tag 1'},
          ]),
          query: {'id__in': '1,2,3', 'page': '1', 'page_size': '100'},
          at: 1,
        );

        expect(await tagIds(), {1});
      });

      test('not if there is another page', () async {
        await record(
          'tags/',
          _page([
            {'id': 1, 'name': 'Tag 1'},
          ], next: true),
          query: {'id__in': '1,2,3'},
          at: 1,
        );

        expect(await tagIds(), {1, 2, 3});
      });

      test('not those saved after the request was sent', () async {
        await record(
          'tags/',
          _page([
            {'id': 2, 'name': 'Again'},
          ]),
          at: 10,
        );
        await record('tags/', _page([]), query: {'id__in': '2,3'}, at: 1);

        expect(await tagIds(), {1, 2});
      });

      test('not with another filter', () async {
        await record(
          'tags/',
          _page([]),
          query: {'id__in': '2,3', 'name__icontains': 'x'},
          at: 1,
        );

        expect(await tagIds(), {1, 2, 3});
      });
    });

    test('"not found" at its own address removes one', () async {
      await record(
        'document_types/',
        _page([
          {'id': 4, 'name': 'Invoice'},
        ]),
      );
      await record('document_types/4/', null, at: 1);

      expect(await database.select(database.documentTypes).get(), isEmpty);
    });
  });

  group('the records that documents refer to', () {
    List<String> asText() => [
      for (final (path, ids) in requested) '$path $ids',
    ];

    test('are requested if they are not saved', () async {
      await record(
        'tags/',
        _page([
          {'id': 5, 'name': 'Saved'},
        ]),
      );
      await documents([
        _document(1, correspondent: 3, documentType: 4, tags: [5, 6]),
        _document(2, correspondent: 2, tags: [7]),
      ]);
      await recorder.idle;

      expect(
        asText(),
        unorderedEquals([
          'correspondents/ [2, 3]',
          'tags/ [6, 7]',
          'document_types/ [4]',
        ]),
      );
    });

    test('100 at a time', () async {
      await documents([
        _document(1, tags: [for (var id = 1; id <= 150; id++) id]),
      ]);
      await recorder.idle;

      expect([for (final (_, ids) in requested) ids.length], [100, 50]);
    });

    test('once while the app runs', () async {
      await documents([_document(1, correspondent: 3)]);
      await documents([_document(2, correspondent: 3)]);
      await recorder.idle;

      expect(asText(), ['correspondents/ [3]']);
    });

    test('not when nothing is missing', () async {
      await documents([_document(1)]);
      await recorder.idle;

      expect(requested, isEmpty);
    });

    test('a failed request is ignored', () async {
      recorder = AnswerRecorder(
        Future.value(database),
        request: (_, _) async => throw Exception('offline'),
      );
      await documents([_document(1, correspondent: 3)]);

      await expectLater(recorder.idle, completes);
    });
  });

  test('a database that cannot be opened is an error to the caller', () async {
    recorder = AnswerRecorder(Future.error(Exception('no database')));

    await expectLater(documents([_document(1)]), throwsException);
  });
}
