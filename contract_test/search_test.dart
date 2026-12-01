@Tags(['contract'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/search/domain/matching.dart';
import 'package:paperless_satchel/features/tags/data/tags_repository.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

const _february = 'Electricity bill February';
const _january = 'Electricity bill January';

void main() {
  final httpClient = createHttpClient();
  tearDownAll(httpClient.close);

  ApiClient clientOf(String? token) =>
      ApiClient(serverUrl: serverUrl, httpClient: httpClient, token: token);

  DocumentsRepository documents() =>
      DocumentsRepository(clientOf(readerApi.token));

  TagsRepository tagsOf(String? token) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    return TagsRepository(client: clientOf(token), database: database);
  }

  Future<List<String>> found(String text) async {
    final page = await documents().page(1, text: text);
    expect(page.count, page.items.length);
    return [for (final document in page.items) document.title];
  }

  group('documents are found by', () {
    for (final text in [
      'bill',
      'BILL',
      'ectricity bil',
      'bill electricity',
      ' bill ',
    ]) {
      test('"$text"', () async {
        expect(await found(text), [_february, _january]);
      });
    }

    for (final text in ['cafe', 'CAFÉ', 'café rec', 'brulee', 'BRÛLÉE']) {
      test('"$text", with and without diacritics', () async {
        expect(await found(text), ['Café receipt']);
      });
    }

    test('other scripts', () async {
      expect(await found('領収書'), ['領収書 2026年3月']);
    });

    test('all words only', () async {
      expect(await found('bill zzzz'), isEmpty);
    });
  });

  test('matches are counted, and have pages in order', () async {
    final pages = [
      for (final number in [1, 2, 3])
        await documents().page(number, pageSize: 3, text: 'document'),
    ];
    expect({for (final page in pages) page.count}, {9});
    expect([for (final page in pages) page.hasNext], [true, true, false]);
    final ids = [
      for (final page in pages)
        for (final document in page.items) document.id,
    ];
    expect(ids, [...ids]..sort((a, b) => b.compareTo(a)));
    expect(ids.toSet(), hasLength(9));
  });

  test('the search for all kinds has three documents and no more', () async {
    final response = expectStatus(
      await readerApi.get('search/', {'query': 'document'}),
      200,
    );
    expect(response.object['documents'], hasLength(3));
    expect((await documents().page(1, text: 'document')).count, 9);
  });

  test('documents can be filtered by a tag', () async {
    final tags = (await tagsOf(readerApi.token).fetch().single).arrived;
    final finance = tags.firstWhere((tag) => tag.name == 'Finance');
    final page = await documents().page(1, tagId: finance.id);
    expect(
      [for (final document in page.items) document.title],
      [_february, _january],
    );
    for (final document in page.items) {
      expect(document.tagIds, contains(finance.id));
    }
  });

  test('tags are found without case and diacritics', () async {
    final created =
        expectStatus(
              await adminApi.post('tags/', {
                'name': 'Contract Müll',
                'matching_algorithm': 0,
              }),
              201,
            ).object['id']!
            as int;
    addTearDown(() => adminApi.delete('tags/$created/'));
    final tags = (await tagsOf(adminApi.token).fetch().last).arrived;
    final matches = matchingNames(
      tags,
      'MULL',
      nameOf: (tag) => tag.name,
      idOf: (tag) => tag.id,
    );
    expect(matches.single.id, created);
  });

  test('a tag below another is in the list once', () async {
    final created = <int>[];
    addTearDown(() async {
      for (final id in created.reversed) {
        await adminApi.delete('tags/$id/');
      }
    });
    Future<int> create(String name, [int? parent]) async {
      final response = await adminApi.post('tags/', {
        'name': name,
        'matching_algorithm': 0,
        'parent': ?parent,
      });
      final id = expectStatus(response, 201).object['id']! as int;
      created.add(id);
      return id;
    }

    final parent = await create('Contract parent');
    final child = await create('Contract child', parent);

    final repository = tagsOf(adminApi.token);
    final update = await repository.fetch().last;
    for (final id in [parent, child]) {
      expect(update.arrived.where((tag) => tag.id == id), hasLength(1));
      expect(update.all, contains(id));
    }
    expect((await repository.cached()).complete, isTrue);
  });

  test('tags of several pages are all read', () async {
    final created = <int>[];
    addTearDown(() async {
      for (final id in created) {
        await adminApi.delete('tags/$id/');
      }
    });
    // Left to the admin, so that the reader does not see them.
    for (var number = 0; number < 260; number++) {
      final response = await adminApi.post('tags/', {
        'name': 'Contract tag $number',
        'matching_algorithm': 0,
      });
      created.add(expectStatus(response, 201).object['id']! as int);
    }
    final repository = tagsOf(adminApi.token);
    final updates = await repository.fetch().toList();
    expect(updates, hasLength(2));
    expect(updates.last.all, containsAll(created));
    expect((await repository.cached()).complete, isTrue);
  });

  test('tags are refused to a user who may not see them', () async {
    final user =
        expectStatus(
              await adminApi.post('users/', {
                'username': 'contract-no-tags',
                'password': 'made-up-password',
                'user_permissions': ['view_document'],
              }),
              201,
            ).object['id']!
            as int;
    addTearDown(() => adminApi.delete('users/$user/'));
    final token = await PaperlessApi(serverUrl)
        .login('contract-no-tags', 'made-up-password');
    await expectLater(
      tagsOf(token).fetch().drain<void>(),
      throwsA(isA<NoPermissionException>()),
    );
  });
}
