import 'package:drift/drift.dart' show Value;

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient fake;
  late NamesRepository repository;

  setUp(() {
    fake = FakeHttpClient();
    repository = NamesRepository(
      ApiClient(
        serverUrl: Uri.parse('https://docs.example.com'),
        httpClient: fake,
        token: 'token',
      ),
    );
  });

  void answerWith(String results) =>
      fake.answer = (_) =>
          answer(200, '{"count":1,"next":null,"results":[$results]}');

  /// The IDs in each request.
  List<Set<int>> asked() => [
    for (final request in fake.requests)
      {
        for (final id in request.url.queryParameters['id__in']!.split(','))
          int.parse(id),
      },
  ];

  test('reads the correspondents that it asks for', () async {
    answerWith('{"id":3,"name":"Northwind"}');
    expect(await repository.correspondents({3, 4}), {3: 'Northwind'});
    expect(fake.requests.single.url.path, '/api/correspondents/');
    expect(asked(), [
      {3, 4},
    ]);
  });

  test('reads the tags that it asks for', () async {
    answerWith('{"id":5,"name":"Tax","color":"#e31a1c","children":[]}');
    expect(await repository.tags({5}), {
      5: const DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C),
    });
    expect(fake.requests.single.url.path, '/api/tags/');
  });

  group('the name of a tag', () {
    late AccountDatabase database;

    setUp(() {
      database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
      addTearDown(database.close);
      repository = NamesRepository(
        ApiClient(
          serverUrl: Uri.parse('https://docs.example.com'),
          httpClient: fake,
          token: 'token',
        ),
        database: database,
      );
    });

    test('is on the device', () async {
      await database
          .into(database.knownTags)
          .insert(
            KnownTagsCompanion.insert(
              id: const Value(5),
              name: 'Saved',
              retrieved: 0,
            ),
          );
      expect(await repository.tag(5), 'Saved');
      expect(fake.requests, isEmpty);
    });

    test('is on the server', () async {
      answerWith('{"id":5,"name":"Tax","color":"#e31a1c"}');
      expect(await repository.tag(5), 'Tax');
      expect(fake.requests.single.url.path, '/api/tags/');
    });

    test('is hidden', () async {
      answerWith('');
      expect(await repository.tag(5), isNull);
    });

    test('is on the server if the device cannot say', () async {
      await database.close();
      answerWith('{"id":5,"name":"Tax","color":"#e31a1c"}');
      expect(await repository.tag(5), 'Tax');
    });
  });

  group('on the device first', () {
    late AccountDatabase database;

    setUp(() async {
      database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
      addTearDown(database.close);
      repository = NamesRepository(
        ApiClient(
          serverUrl: Uri.parse('https://docs.example.com'),
          httpClient: fake,
          token: 'token',
        ),
        database: database,
      );
      await database
          .into(database.knownTags)
          .insert(
            KnownTagsCompanion.insert(
              id: const Value(5),
              name: 'Saved',
              color: const Value(0xFF000000),
              retrieved: 0,
            ),
          );
      await database
          .into(database.documentTypes)
          .insert(
            DocumentTypesCompanion.insert(
              id: const Value(4),
              name: 'Invoice',
              retrieved: 0,
            ),
          );
    });

    test('tags come from the device, then from the server', () async {
      answerWith('{"id":5,"name":"Tax","color":"#e31a1c"}');

      expect(await repository.tagsSavedThenNew({5}).toList(), [
        {5: const DocumentTag(id: 5, name: 'Saved', color: 0xFF000000)},
        {5: const DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C)},
      ]);
    });

    test('tags come only from the server if some are not saved', () async {
      answerWith('{"id":5,"name":"Tax","color":"#e31a1c"}');

      expect(await repository.tagsSavedThenNew({5, 6}).toList(), [
        {5: const DocumentTag(id: 5, name: 'Tax', color: 0xFFE31A1C)},
      ]);
    });

    test('saved tags stay if the server fails', () async {
      fake.answer = (_) => throw const SocketException('offline');

      expect(await repository.tagsSavedThenNew({5, 6}).toList(), [
        {5: const DocumentTag(id: 5, name: 'Saved', color: 0xFF000000)},
      ]);
    });

    test('a document type is on the device', () async {
      expect(await repository.documentType(4), 'Invoice');
      expect(fake.requests, isEmpty);
    });

    test('a document type is on the server', () async {
      answerWith('{"id":2,"name":"Letter"}');

      expect(await repository.documentType(2), 'Letter');
      expect(fake.requests.single.url.path, '/api/document_types/');
    });
  });

  for (final color in ['""', '"blue"', '"#12"', '"#e31a1cff"', 'null']) {
    test('a tag with the color $color has none', () async {
      answerWith('{"id":5,"name":"Tax","color":$color}');
      expect(await repository.tags({5}), {
        5: const DocumentTag(id: 5, name: 'Tax'),
      });
    });
  }

  test('asks for nothing without IDs, which would be for everything', () async {
    expect(await repository.correspondents({}), isEmpty);
    expect(await repository.tags({}), isEmpty);
    expect(fake.requests, isEmpty);
  });

  test('asks for many IDs in several requests', () async {
    fake.answer = (request) {
      final id = request.url.queryParameters['id__in']!.split(',').first;
      return answer(
        200,
        '{"count":1,"next":null,"results":[{"id":$id,"name":"Name $id"}]}',
      );
    };
    final ids = {for (var id = 1; id <= 250; id++) id};
    expect(await repository.correspondents(ids), {
      1: 'Name 1',
      101: 'Name 101',
      201: 'Name 201',
    });
    expect([for (final set in asked()) set.length], [100, 100, 50]);
    expect({for (final set in asked()) ...set}, ids);
    for (final request in fake.requests) {
      expect(request.url.queryParameters['page'], '1');
      expect(request.url.queryParameters['page_size'], '100');
    }
  });

  for (final result in ['{"id":5}', '{"id":"5","name":"Tax"}', '7']) {
    test('$result is an unexpected answer', () async {
      answerWith(result);
      await expectLater(
        repository.correspondents({5}),
        throwsA(isA<UnexpectedAnswerException>()),
      );
      await expectLater(
        repository.tags({5}),
        throwsA(isA<UnexpectedAnswerException>()),
      );
    });
  }

  test('the text of a tag does not hold its name', () {
    const tag = DocumentTag(id: 5, name: 'Private', color: 0xFF000000);
    expect('$tag', isNot(contains('Private')));
    expect(tag.copyWith(name: 'x').name, 'x');
    expect(tag.copyWith(name: 'x').color, 0xFF000000);
  });
}
