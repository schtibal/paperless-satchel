import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_view_dto.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_views_repository.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';

import '../../../support/fake_http_client.dart';
import '../../../support/fake_saved_views_server.dart';
import '../../../support/schema_samples.dart';

final _bills = tagView(4, 'Bills', 5, icon: 'receipt');
final _inbox = tagView(9, 'Inbox', 1, icon: 'inbox');
final _taxes = tagView(2, 'Taxes', 6);

void main() {
  late FakeSavedViewsServer server;
  late AccountDatabase database;
  late SavedViewsRepository repository;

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
    server = FakeSavedViewsServer();
    database = openDatabase('a');
    repository = SavedViewsRepository(
      client: server.client(),
      database: database,
    );
  });

  group('the saved schema', () {
    test('a view fits it', () {
      final schema = readSchema('SavedView');
      // These have types that the samples do not support.
      const others = {'filter_rules', 'icon', 'display_mode', 'display_fields'};
      final fields = SavedViewDto.fields.where((f) => !others.contains(f));
      final icon = (readSchema('IconEnum')['enum']! as List<Object?>).first;
      for (final sample in schemaSamples(schema, fields)) {
        final dto = SavedViewDto.fromJson({
          ...sample,
          'filter_rules': [],
          'icon': icon,
          'display_mode': 'table',
          'display_fields': ['title'],
        });
        expect(dto.toEntity().id, 1);
      }
      final properties = schema['properties']! as Map<String, Object?>;
      expect(properties.keys, containsAll(SavedViewDto.fields));
      final rules = readSchema('SavedViewFilterRule');
      for (final sample in schemaSamples(rules, ['value'])) {
        final rule = FilterRuleDto.fromJson({...sample, 'rule_type': 6});
        expect(rule.toEntity().type, 6);
      }
    });

    test('every rule type of the server is known', () {
      final types = readSchema('RuleTypeEnum')['enum']! as List<Object?>;
      expect(types, isNotEmpty);
      for (final type in types.cast<int>()) {
        expect(
          () => filterParameters([FilterRule(type, '1')]),
          returnsNormally,
          reason: '$type',
        );
      }
    });

    test('a page of views has the form in it', () {
      final schema = readSchema('PaginatedSavedViewList');
      final properties = schema['properties']! as Map<String, Object?>;
      expect(properties['results'], {
        'type': 'array',
        'items': {r'$ref': '#/components/schemas/SavedView'},
      });
    });
  });

  test('an empty icon, sort field or mode is none', () {
    final view = SavedViewDto.fromJson({
      ...savedViewJson(_bills),
      'icon': '',
      'sort_field': '',
      'display_mode': '',
      'display_fields': 'title',
    }).toEntity();
    expect(view.icon, isNull);
    expect(view.sortField, isNull);
    expect(view.displayMode, isNull);
    expect(view.displayFields, isNull);
  });

  test('there is nothing at first', () async {
    expect(await repository.cached(), const CachedViews());
  });

  test('views are read in the order of the server, and kept', () async {
    server.views = [_bills, _inbox, _taxes];
    expect(await repository.fetchViews(), [_bills, _inbox, _taxes]);
    expect(server.requests.single.queryParameters, {
      'ordering': 'name',
      'page': '1',
      'page_size': '100',
    });
    expect((await repository.cached()).views, [_bills, _inbox, _taxes]);
  });

  test('all pages are read', () async {
    server.views = [
      for (var id = 1; id <= 230; id++) tagView(id, 'View $id', id),
    ];
    expect(await repository.fetchViews(), server.views);
    expect(server.requests.map((r) => r.queryParameters['page']), [
      '1',
      '2',
      '3',
    ]);
    expect((await repository.cached()).views, server.views);
  });

  test('views that are gone are no longer kept', () async {
    server.views = [_bills, _inbox, _taxes];
    await repository.fetchViews();
    server.views = [_taxes, _bills];
    await repository.fetchViews();
    expect((await repository.cached()).views, [_taxes, _bills]);
  });

  test('a user who may not see saved views has none', () async {
    server.views = [_bills];
    await repository.fetchViews();
    server.instead = (path, _) => answer(403, '{"detail":"No."}');
    expect(await repository.fetchViews(), isEmpty);
    expect((await repository.cached()).views, isEmpty);
  });

  test('a failure keeps what is there', () async {
    server.views = [_bills];
    await repository.fetchViews();
    server.instead = (path, _) => answer(500, '{}');
    await expectLater(
      repository.fetchViews(),
      throwsA(isA<ServerErrorException>()),
    );
    expect((await repository.cached()).views, [_bills]);
  });

  test('settings are read from the user settings, and kept', () async {
    server.settings = {
      'sidebar_views_visible_ids': [9, 4],
      'sidebar_views_sort_order': [4],
      'sidebar_views_show_count': false,
    };
    const expected = ViewSettings(
      sidebarIds: [9, 4],
      sidebarOrder: [4],
      showCounts: false,
    );
    final (settings, user) = await repository.fetchSettings();
    expect(settings, expected);
    expect(
      user,
      const ServerUser(displayName: 'someone', permissions: {'view_savedview'}),
    );
    expect(server.requests.single.path, 'ui_settings/');
    final cached = await repository.cached();
    expect(cached.settings, expected);
    expect(cached.user, user);
  });

  test('settings without saved views have the defaults', () async {
    server.instead = (path, _) =>
        answer(200, '{"settings":{"language":"de-de"}}');
    expect(await repository.fetchSettings(), (
      const ViewSettings(),
      const ServerUser(),
    ));
  });

  test('a count asks for the view rules, one ID, and keeps it', () async {
    server
      ..views = [_bills, _inbox]
      ..counts = {'5': 12};
    await repository.fetchViews();
    server.http.requests.clear();
    expect(await repository.fetchCount(_bills), 12);
    expect(server.requests.single.path, 'documents/');
    expect(server.requests.single.queryParameters, {
      'tags__id__all': '5',
      'fields': 'id',
      'page': '1',
      'page_size': '1',
    });
    expect((await repository.cached()).counts, {4: 12});
  });

  test('a view with an unknown rule is not counted', () async {
    const view = SavedView(
      id: 3,
      name: 'New',
      filterRules: [FilterRule(99, '1')],
    );
    await expectLater(
      repository.fetchCount(view),
      throwsA(isA<UnknownFilterRuleException>()),
    );
    expect(server.requests, isEmpty);
  });

  test('a changed view loses its count, an unchanged one keeps it', () async {
    server
      ..views = [_bills, _inbox]
      ..counts = {'5': 12, '1': 3};
    await repository.fetchViews();
    await repository.fetchCount(_bills);
    await repository.fetchCount(_inbox);
    server.views = [
      _bills.copyWith(name: 'Paid bills', icon: 'cash'),
      _inbox.copyWith(sortReverse: false),
    ];
    await repository.fetchViews();
    expect((await repository.cached()).counts, {4: 12});
  });

  test('each account keeps its own', () async {
    server.views = [_bills];
    await repository.fetchViews();
    final other = SavedViewsRepository(
      client: server.client(),
      database: openDatabase('b'),
    );
    expect(await other.cached(), const CachedViews());
  });
}
