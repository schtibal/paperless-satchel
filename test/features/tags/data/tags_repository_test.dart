import 'dart:async';

import 'package:drift/drift.dart' show InsertMode, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/whole_list.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/data/tag_dto.dart';
import 'package:paperless_satchel/features/tags/data/tags_repository.dart';

import '../../../support/fake_http_client.dart';
import '../../../support/recording_client.dart';
import '../../../support/fake_tags_server.dart';
import '../../../support/schema_samples.dart';

void main() {
  late FakeTagsServer server;
  late AccountDatabase database;
  late TagsRepository repository;

  TagsRepository repositoryOn(AccountDatabase database) => TagsRepository(
    client: recordingClient(server.client, database),
    database: database,
  );

  AccountDatabase openDatabase(String id) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: id);
    addTearDown(database.close);
    return database;
  }

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    server = FakeTagsServer([]);
    database = openDatabase('a');
    repository = repositoryOn(database);
  });

  test('a tag fits the saved schema', () {
    for (final sample in schemaSamples(readSchema('Tag'), TagDto.fields)) {
      expect(TagDto.fromJson(sample).id, 1);
    }
  });

  test('there are none at first, and that is not complete', () async {
    expect(
      await repository.cached(),
      const CachedList<DocumentTag>(items: [], complete: false),
    );
  });

  test('all are read and kept, with colors and documents', () async {
    server.tags = const [
      DocumentTag(id: 3, name: 'Müll', color: 0xFF33A02C, documentCount: 1200),
      DocumentTag(id: 4, name: 'Plain', documentCount: 0),
    ];
    expect(await repository.fetch().toList(), [
      ListUpdate(server.tags, all: const {3, 4}),
    ]);
    final url = server.client.requests.single.url;
    expect(url.path, '/api/tags/');
    expect(url.queryParameters, {
      'ordering': 'name',
      'page': '1',
      'page_size': '250',
    });
    final cached = await repository.cached();
    expect(
      {for (final tag in cached.items) tag.name: tag.documentCount},
      {'Müll': 1200, 'Plain': 0},
    );
    expect(cached.items, unorderedEquals(server.tags));
    expect(cached.complete, isTrue);
  });

  test('those of several pages arrive page by page', () async {
    server.tags = manyTags(600);
    final updates = await repository.fetch().toList();
    expect(
      [for (final update in updates) update.arrived.length],
      [250, 250, 100],
    );
    expect(updates[0].all, isNull);
    expect(updates[2].all, hasLength(600));
    expect((await repository.cached()).items, hasLength(600));
  });

  test('those that are gone are deleted, and changes are kept', () async {
    server.tags = manyTags(3);
    await repository.fetch().drain<void>();
    server.tags = const [
      DocumentTag(id: 2, name: 'New name', documentCount: 8),
    ];
    await repository.fetch().drain<void>();
    expect((await repository.cached()).items, server.tags);
  });

  test('a failure keeps what is there', () async {
    server.tags = manyTags(600);
    await repository.fetch().drain<void>();
    server
      ..tags = manyTags(300)
      ..instead = (request) => request == 5 ? answer(500, '{}') : null;
    await expectLater(
      repository.fetch().drain<void>(),
      throwsA(isA<ServerErrorException>()),
    );
    final cached = await repository.cached();
    expect(cached.items, hasLength(600));
    expect(cached.complete, isTrue);
  });

  test(
    'a list that keeps changing is not complete, and deletes none',
    () async {
      server.tags = manyTags(600);
      await repository.fetch().drain<void>();
      server.before = (request) {
        server.tags = manyTags(600 - request);
      };
      final updates = await repository.fetch().toList();
      expect(updates.every((update) => update.all == null), isTrue);
      final cached = await repository.cached();
      expect(cached.items, hasLength(600));
      expect(cached.complete, isFalse);
    },
  );

  test('can be given up', () async {
    server.before = (_) => Completer<void>().future;
    final cancel = Completer<void>();
    final done = expectLater(
      repository.fetch(cancel: cancel.future).drain<void>(),
      throwsA(isA<RequestCancelledException>()),
    );
    cancel.complete();
    await done;
  });

  test('those saved without a number of documents get it', () async {
    await database
        .into(database.knownTags)
        .insert(KnownTagsCompanion.insert(name: 'Old', retrieved: 0));
    expect((await repository.cached()).items.single.documentCount, isNull);
    server.tags = const [DocumentTag(id: 1, name: 'Old', documentCount: 4)];
    await repository.fetch().drain<void>();
    expect((await repository.cached()).items.single.documentCount, 4);
  });

  test('one saved by another request while the list is read stays', () async {
    server.tags = manyTags(2);
    server.before = (page) => database
        .into(database.knownTags)
        .insert(
          KnownTagsCompanion.insert(
            id: const Value(99),
            name: 'New',
            retrieved: DateTime.now().microsecondsSinceEpoch,
          ),
          mode: InsertMode.insertOrReplace,
        );
    await repository.fetch().drain<void>();

    expect({
      for (final tag in (await repository.cached()).items) tag.id,
    }, contains(99));
  });

  test('belong to one account', () async {
    server.tags = manyTags(2);
    await repository.fetch().drain<void>();
    final other = repositoryOn(openDatabase('b'));
    expect((await other.cached()).items, isEmpty);
  });
}
