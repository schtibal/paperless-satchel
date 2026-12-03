@Tags(['contract'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_views_repository.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

/// The views are the admin's, which the reader does not see. The documents of
/// their rules are asked for as the reader, whose documents no other test
/// changes. Only this file changes the admin's user settings.
void main() {
  final httpClient = createHttpClient();
  tearDownAll(httpClient.close);

  ApiClient clientOf(PaperlessApi api) =>
      ApiClient(serverUrl: serverUrl, httpClient: httpClient, token: api.token);

  SavedViewsRepository repositoryOf(PaperlessApi api) {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    return SavedViewsRepository(client: clientOf(api), database: database);
  }

  /// All documents of the reader.
  late List<DocumentSummary> all;

  /// The admin's views, by name.
  final created = <String, int>{};

  Future<int> create(
    String name,
    List<(int, String?)> rules, {
    String? sortField,
    bool reverse = false,
    String? icon,
    String? mode,
  }) async {
    final response = await adminApi.post('saved_views/', {
      'name': name,
      'sort_field': sortField,
      'sort_reverse': reverse,
      'icon': ?icon,
      'display_mode': ?mode,
      'filter_rules': [
        for (final (type, value) in rules) {'rule_type': type, 'value': value},
      ],
    });
    return created[name] = expectStatus(response, 201).object['id']! as int;
  }

  setUpAll(() async {
    final page = await DocumentsRepository(clientOf(readerApi))
        .page(1, pageSize: 100);
    all = page.items;
    expect(page.hasNext, isFalse);

    final tagged = all.firstWhere((document) => document.tagIds.isNotEmpty);
    final dates = [for (final document in all) document.created]..sort();
    final middle = dates[dates.length ~/ 2].toIso8601String();

    await create(
      'Contract tag',
      [(6, '${tagged.tagIds.first}')],
      sortField: 'created',
      reverse: true,
      icon: 'receipt',
      mode: 'table',
    );
    await create('Contract no correspondent', [(3, null)], sortField: 'title');
    await create('Contract from', [(44, middle.substring(0, 10))]);
    await create('Contract untagged', [(7, 'false')], sortField: 'added');

    expectStatus(
      await adminApi.post('ui_settings/', {
        'settings': {
          'saved_views': {
            'sidebar_views_visible_ids': [
              created['Contract no correspondent'],
              created['Contract tag'],
            ],
            'sidebar_views_sort_order': [created['Contract tag']],
            'sidebar_views_show_count': false,
            'dashboard_views_visible_ids': [
              created['Contract from'],
              created['Contract tag'],
            ],
            'dashboard_views_sort_order': [created['Contract tag']],
          },
        },
      }),
      200,
    );
  });

  tearDownAll(() async {
    for (final id in created.values) {
      expectStatus(await adminApi.delete('saved_views/$id/'), 204);
    }
  });

  test('the views of the user are read with all their settings', () async {
    final views = await repositoryOf(adminApi).fetchViews();
    final tag = views.singleWhere((view) => view.name == 'Contract tag');
    expect(tag.icon, 'receipt');
    expect(tag.displayMode, 'table');
    expect(tag.sortField, 'created');
    expect(tag.sortReverse, isTrue);
    expect(tag.filterRules.single.type, 6);
    final none = views.singleWhere(
      (view) => view.name == 'Contract no correspondent',
    );
    expect(none.filterRules, const [FilterRule(3, null)]);
    // The server's default.
    expect(none.icon, 'funnel');
    expect(none.displayMode, isNull);
  });

  test('they come in the order of their names', () async {
    final names = [
      for (final view in await repositoryOf(adminApi).fetchViews()) view.name,
    ];
    expect(names, [...names]..sort());
  });

  test('version 10 has no visibility in a view', () async {
    final views = expectStatus(await adminApi.get('saved_views/'), 200);
    for (final view in views.results) {
      expect(view.keys, isNot(contains('show_on_dashboard')));
      expect(view.keys, isNot(contains('show_in_sidebar')));
    }
  });

  test('the user chooses which are in the sidebar, in which order', () async {
    final repository = repositoryOf(adminApi);
    final views = await repository.fetchViews();
    final (settings, _) = await repository.fetchSettings();
    expect(settings.showCounts, isFalse);
    expect(
      [for (final view in settings.dashboard(views)) view.name],
      ['Contract tag', 'Contract from'],
    );
    expect(
      [for (final view in settings.sidebar(views)) view.name],
      ['Contract tag', 'Contract no correspondent'],
    );
  });

  test('another user has their own', () async {
    final repository = repositoryOf(readerApi);
    final views = await repository.fetchViews();
    expect(views.map((view) => view.name), ['Unpaid invoices']);
    final (settings, _) = await repository.fetchSettings();
    expect(settings.sidebar(views), isEmpty);
    expect(settings.dashboard(views), isEmpty);
    expect(settings.showCounts, isTrue);
  });

  group('the documents of a view', () {
    late Map<String, SavedView> views;

    setUpAll(() async {
      views = {
        for (final view in await repositoryOf(adminApi).fetchViews())
          view.name: view,
      };
    });

    Future<List<DocumentSummary>> documentsOf(String name) async {
      final view = views[name]!;
      final parameters = filterParameters(view.filterRules);
      final page = await DocumentsRepository(clientOf(readerApi)).page(
        1,
        pageSize: 100,
        filter: (
          parameters: parameters,
          ordering: viewOrdering(
            view.sortField,
            reverse: view.sortReverse,
            parameters: parameters,
          ),
        ),
      );
      expect(page.hasNext, isFalse);
      expect(page.count, page.items.length);
      return page.items;
    }

    List<int> ids(Iterable<DocumentSummary> documents) => [
      for (final document in documents) document.id,
    ];

    test('with a tag, in their order', () async {
      final tagId = views['Contract tag']!.filterRules.single.value!;
      final expected =
          all
              .where((document) => document.tagIds.contains(int.parse(tagId)))
              .toList()
            ..sort(
              (a, b) => b.created != a.created
                  ? b.created.compareTo(a.created)
                  : b.id.compareTo(a.id),
            );
      expect(expected, isNotEmpty);
      expect(ids(await documentsOf('Contract tag')), ids(expected));
    });

    test('without a correspondent', () async {
      final documents = await documentsOf('Contract no correspondent');
      final expected = all.where((d) => d.correspondentId == null);
      expect(expected, isNotEmpty);
      expect(ids(documents), unorderedEquals(ids(expected)));
    });

    test('created on or after a date', () async {
      final rule = views['Contract from']!.filterRules.single;
      final from = DateTime.parse(rule.value!);
      final expected = all.where((d) => !d.created.isBefore(from));
      expect(expected.length, inExclusiveRange(0, all.length));
      expect(
        ids(await documentsOf('Contract from')),
        unorderedEquals(ids(expected)),
      );
    });

    test('without tags', () async {
      final expected = all.where((d) => d.tagIds.isEmpty);
      expect(
        ids(await documentsOf('Contract untagged')),
        unorderedEquals(ids(expected)),
      );
    });

    test('are counted as the server counts them', () async {
      final repository = repositoryOf(readerApi);
      final count = await repository.fetchCount(views['Contract tag']!);
      expect(count, (await documentsOf('Contract tag')).length);
    });
  });
}
