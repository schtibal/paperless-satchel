import 'dart:async';

import 'package:drift/drift.dart' show InsertMode, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/correspondents/data/correspondents_repository.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';

import '../../../support/fake_correspondents_server.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/recording_client.dart';

void main() {
  late FakeCorrespondentsServer server;
  late AccountDatabase database;
  late CorrespondentsRepository repository;

  CorrespondentsRepository repositoryOn(AccountDatabase database) =>
      CorrespondentsRepository(
        client: recordingClient(server.client, database),
        database: database,
      );

  AccountDatabase openDatabase(String id) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: id);
    addTearDown(database.close);
    return database;
  }

  setUp(() {
    server = FakeCorrespondentsServer([]);
    database = openDatabase('a');
    repository = repositoryOn(database);
  });

  Future<List<CorrespondentsUpdate>> fetch({
    int firstCount = 20,
    CorrespondentSort sort = const CorrespondentSort(),
  }) => repository.fetch(firstCount: firstCount, sort: sort).toList();

  Set<int> ids(Iterable<Correspondent> items) => {
    for (final item in items) item.id,
  };

  Future<Set<int>> cachedIds() async => ids((await repository.cached()).items);

  test('there is nothing at first, and that is not complete', () async {
    expect(
      await repository.cached(),
      const CachedCorrespondents(items: [], complete: false),
    );
  });

  test('a short list is one request', () async {
    server.correspondents = [
      Correspondent(
        id: 3,
        name: 'Café Müller',
        documentCount: 2,
        lastDocument: DateTime(2026, 2, 15),
      ),
      const Correspondent(id: 4, name: 'Nobody', documentCount: 0),
    ];
    final updates = await fetch();

    expect(updates, [
      CorrespondentsUpdate(server.correspondents, all: const {3, 4}),
    ]);
    expect(server.client.requests.single.url.path, '/api/correspondents/');
    expect(server.asked.single, {
      'ordering': 'name',
      'last_correspondence': 'true',
      'page': '1',
      'page_size': '20',
    });
    final cached = await repository.cached();
    expect(cached.items, unorderedEquals(server.correspondents));
    expect(cached.complete, isTrue);
  });

  test('an empty list is complete', () async {
    expect((await fetch()).single.all, isEmpty);
    expect((await repository.cached()).complete, isTrue);
  });

  for (final (key, descending, ordering) in [
    (CorrespondentSortKey.name, false, 'name'),
    (CorrespondentSortKey.name, true, '-name'),
    (CorrespondentSortKey.documentCount, false, 'document_count,name'),
    (CorrespondentSortKey.documentCount, true, '-document_count,name'),
    (CorrespondentSortKey.lastDocument, false, 'last_correspondence,name'),
    (CorrespondentSortKey.lastDocument, true, '-last_correspondence,name'),
  ]) {
    test('the first request is in the order $ordering', () async {
      await fetch(
        sort: CorrespondentSort(key: key, descending: descending),
      );
      expect(server.asked.single['ordering'], ordering);
      expect(server.asked.single['last_correspondence'], 'true');
    });
  }

  test('the rest is the whole list by name, in large pages', () async {
    server.correspondents = manyCorrespondents(600);
    final updates = await fetch(
      firstCount: 30,
      sort: const CorrespondentSort(descending: true),
    );

    expect(
      [
        for (final query in server.asked)
          (query['ordering'], query['page'], query['page_size']),
      ],
      [
        ('-name', '1', '30'),
        ('name', '1', '250'),
        ('name', '2', '250'),
        ('name', '3', '250'),
      ],
    );
    expect(
      [for (final update in updates) update.arrived.length],
      [
        30, 250, 250, 100, //
      ],
    );
    expect(ids(updates.first.arrived), contains(600));
    expect(
      [for (final update in updates) update.all?.length],
      [
        null, null, null, 600, //
      ],
    );
    expect(await cachedIds(), hasLength(600));
  });

  test('requests come one after another', () async {
    server.correspondents = manyCorrespondents(600);
    var running = 0;
    var most = 0;
    server.before = (_) async {
      running++;
      if (running > most) most = running;
      await Future<void>.delayed(const Duration(milliseconds: 1));
      running--;
    };
    await fetch();
    expect(most, 1);
  });

  test('what arrived is saved, also when the rest fails', () async {
    server.correspondents = manyCorrespondents(600);
    server.instead = (request) => request == 3 ? answer(500, '') : null;
    final updates = <CorrespondentsUpdate>[];
    await expectLater(
      repository
          .fetch(firstCount: 20, sort: const CorrespondentSort())
          .forEach(updates.add),
      throwsA(isA<ServerErrorException>()),
    );
    expect(updates, hasLength(2));
    expect(await cachedIds(), hasLength(250));
    expect((await repository.cached()).complete, isFalse);
  });

  test('a failure does not make a complete list incomplete', () async {
    server.correspondents = manyCorrespondents(3);
    await fetch();
    server.instead = (_) => answer(500, '');
    await expectLater(fetch(), throwsA(isA<ServerErrorException>()));
    expect((await repository.cached()).complete, isTrue);
    expect(await cachedIds(), hasLength(3));
  });

  test('entries that changed are updated, and lose their date', () async {
    server.correspondents = [
      Correspondent(
        id: 1,
        name: 'Old',
        documentCount: 1,
        lastDocument: DateTime(2026),
      ),
    ];
    await fetch();
    server.correspondents = [
      const Correspondent(id: 1, name: 'New', documentCount: 0),
    ];
    await fetch();
    expect((await repository.cached()).items, server.correspondents);
  });

  test('entries that are gone leave once the list is there', () async {
    server.correspondents = manyCorrespondents(300);
    await fetch();
    server.correspondents = manyCorrespondents(300)
      ..removeWhere((item) => item.id == 5 || item.id == 290);

    final seen = <int>[];
    await for (final update in repository.fetch(
      firstCount: 20,
      sort: const CorrespondentSort(),
    )) {
      seen.add((await cachedIds()).length);
      if (update.all case final all?) expect(all, hasLength(298));
    }
    expect(seen, [300, 300, 298]);
    expect(await cachedIds(), isNot(contains(290)));
  });

  test('one saved by another request while the list is read stays', () async {
    server.correspondents = manyCorrespondents(300);
    server.before = (request) => database
        .into(database.correspondents)
        .insert(
          CorrespondentsCompanion.insert(
            id: const Value(999),
            name: 'New',
            documentCount: 1,
            retrieved: DateTime.now().microsecondsSinceEpoch,
          ),
          mode: InsertMode.insertOrReplace,
        );
    await fetch();

    expect(await cachedIds(), contains(999));
  });

  test('a list that changes between pages is requested again', () async {
    server.correspondents = manyCorrespondents(600);
    // 251 moves from the second page to the first.
    server.before = (request) {
      if (request == 3) {
        server.correspondents = manyCorrespondents(600)..removeAt(0);
      }
    };
    final updates = await fetch(firstCount: 20);

    expect(updates.last.all, hasLength(599));
    expect(updates.last.all, isNot(contains(1)));
    expect(server.asked, hasLength(1 + 3 + 3));
    expect(await cachedIds(), updates.last.all);
    expect((await repository.cached()).complete, isTrue);
  });

  test('a page that is gone means that the list changed', () async {
    server.correspondents = manyCorrespondents(501);
    server.before = (request) {
      if (request == 4) server.correspondents = manyCorrespondents(500);
    };
    final updates = await fetch(firstCount: 20);
    expect(updates.last.all, hasLength(500));
    expect(await cachedIds(), hasLength(500));
  });

  test('a list that keeps changing deletes nothing', () async {
    server.correspondents = manyCorrespondents(600);
    await fetch();
    var gone = 0;
    server.before = (request) {
      if (server.asked.last['page'] == '2') {
        server.correspondents = manyCorrespondents(600)..removeRange(0, ++gone);
      }
    };
    final before = server.asked.length;
    final updates = await fetch(firstCount: 20);

    expect(server.asked.length - before, 1 + 3 + 3);
    expect(updates.last.all, isNull);
    expect(await cachedIds(), hasLength(600));
    expect((await repository.cached()).complete, isFalse);
  });

  test('a renamed one that comes twice does not hide a missing one', () async {
    server.correspondents = manyCorrespondents(600);
    server.before = (request) {
      if (request == 3) {
        // From the first page to the last, so that 251 is never seen.
        server.correspondents = [
          for (final item in manyCorrespondents(600))
            item.id == 1 ? item.copyWith(name: 'Zz') : item,
        ];
      }
    };
    final updates = await fetch(firstCount: 20);
    expect(updates.last.all, hasLength(600));
    expect(await cachedIds(), hasLength(600));
  });

  test('each account has its own', () async {
    server.correspondents = manyCorrespondents(3);
    await fetch();
    final other = repositoryOn(openDatabase('b'));
    expect((await other.cached()).items, isEmpty);
    expect((await other.cached()).complete, isFalse);
  });

  test('a cancelled request saves nothing, and is the last', () async {
    server.correspondents = manyCorrespondents(600);
    final cancel = Completer<void>();
    server.before = (request) async {
      if (request < 2) return;
      cancel.complete();
      await Completer<void>().future;
    };
    await expectLater(
      repository
          .fetch(
            firstCount: 20,
            sort: const CorrespondentSort(),
            cancel: cancel.future,
          )
          .drain<void>(),
      throwsA(isA<RequestCancelledException>()),
    );
    expect(server.asked, hasLength(2));
    expect(await cachedIds(), hasLength(20));
  });

  for (final result in [
    '{"id":5}',
    '{"id":"5","name":"x","document_count":0,"last_correspondence":null}',
    '{"id":5,"name":null,"document_count":0,"last_correspondence":null}',
    '{"id":5,"name":"x","document_count":"many","last_correspondence":null}',
    '{"id":5,"name":"x","document_count":0,"last_correspondence":"soon"}',
    '7',
  ]) {
    test('$result is an unexpected answer', () async {
      server.instead = (_) =>
          answer(200, '{"count":1,"next":null,"results":[$result]}');
      await expectLater(fetch(), throwsA(isA<UnexpectedAnswerException>()));
      expect(await cachedIds(), isEmpty);
    });
  }
}
