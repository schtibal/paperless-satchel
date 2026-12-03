import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_views_repository.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';

import '../../../support/fake_http_client.dart';
import '../../../support/fake_saved_views_server.dart';

final _bills = tagView(4, 'Bills', 5);
final _inbox = tagView(9, 'Inbox', 1);
final _taxes = tagView(2, 'Taxes', 6);

const _sidebar = {
  'sidebar_views_visible_ids': [9, 4],
  'sidebar_views_sort_order': [9],
};

void main() {
  late FakeSavedViewsServer server;
  late Map<String, AccountDatabase> databases;
  late ProviderContainer container;
  late DateTime now;

  AccountDatabase database(String id) => databases.putIfAbsent(id, () {
    final database = AccountDatabase(NativeDatabase.memory(), accountId: id);
    addTearDown(database.close);
    return database;
  });

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    server = FakeSavedViewsServer(
      views: [_bills, _inbox, _taxes],
      settings: _sidebar,
      counts: {'5': 12, '1': 3, '6': 40},
    );
    databases = {};
    now = DateTime(2026, 12, 4, 10);
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWith(
          (ref, id) async => server.client('https://docs.example.com/$id'),
        ),
        accountDatabaseProvider.overrideWith((ref, id) async => database(id)),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
  });

  /// Waits until the views of [account] are no longer loading.
  Future<SavedViewsState> settled([String account = 'a']) async {
    final provider = savedViewsNotifierProvider(account);
    container.listen(provider, (_, _) {});
    for (var i = 0; i < 100; i++) {
      await pumpEventQueue();
      final state = container.read(provider);
      if (state.read && !state.loading) return state;
    }
    fail('The views did not settle.');
  }

  /// Saves what the server has on the device, as an earlier session did.
  Future<void> cache([String account = 'a']) async {
    final repository = SavedViewsRepository(
      client: server.client(),
      database: database(account),
    );
    await repository.fetchViews();
    await repository.fetchSettings();
    await repository.fetchCount(_bills);
    server.http.requests.clear();
  }

  test('are the views of the server, with the settings and counts', () async {
    final state = await settled();
    expect(state.views, [_bills, _inbox, _taxes]);
    expect(state.sidebar, [_inbox, _bills]);
    expect(state.counts, {9: 3, 4: 12});
    expect(state.fetched, isTrue);
    expect(state.error, isNull);
    expect(state.user.displayName, 'someone');
  });

  test('counts only the views in the sidebar', () async {
    await settled();
    final counted = [
      for (final request in server.requests)
        if (request.path == 'documents/')
          request.queryParameters['tags__id__all'],
    ];
    expect(counted, unorderedEquals(['1', '5']));
  });

  test('counts nothing when the user turned counts off', () async {
    server.settings = {..._sidebar, 'sidebar_views_show_count': false};
    final state = await settled();
    expect(state.counts, isEmpty);
    expect(state.settings.showCounts, isFalse);
    expect(server.requests.map((r) => r.path), isNot(contains('documents/')));
  });

  test('shows what the device has first', () async {
    await cache();
    final views = Completer<void>();
    server.before = (path) => path == 'saved_views/' ? views.future : null;
    final provider = savedViewsNotifierProvider('a');
    container.listen(provider, (_, _) {});
    await pumpEventQueue(times: 50);

    final state = container.read(provider);
    expect(state.read, isTrue);
    expect(state.loading, isTrue);
    expect(state.fetched, isFalse);
    expect(state.views, [_bills, _inbox, _taxes]);
    expect(state.sidebar, [_inbox, _bills]);
    expect(state.counts, {4: 12});
    views.complete();
  });

  test('offline, keeps what the device has, and says why', () async {
    await cache();
    server.instead = (path, _) => throw const SocketException('offline');
    final state = await settled();
    expect(state.views, [_bills, _inbox, _taxes]);
    expect(state.counts, {4: 12});
    expect(state.fetched, isFalse);
    expect(state.error, isA<NoConnectionException>());
  });

  test('a count that fails keeps the one of the device', () async {
    await cache();
    server.instead = (path, query) =>
        path == 'documents/' ? answer(500, '{}') : null;
    final state = await settled();
    expect(state.counts, {4: 12});
    expect(state.error, isNull);
  });

  test('a view with an unknown rule is not counted', () async {
    server.views = [
      _bills,
      _inbox.copyWith(filterRules: const [FilterRule(99, '1')]),
    ];
    final state = await settled();
    expect(state.counts, {4: 12});
    expect(state.error, isNull);
  });

  test('a refresh asks again, a quiet one not soon after', () async {
    await settled();
    server.http.requests.clear();
    final notifier = container.read(savedViewsNotifierProvider('a').notifier);

    await notifier.refresh(quiet: true);
    expect(server.requests, isEmpty);

    now = now.add(const Duration(seconds: 11));
    server.views = [_bills, _inbox];
    await notifier.refresh(quiet: true);
    expect(server.requests.map((r) => r.path), contains('saved_views/'));
    expect(container.read(savedViewsNotifierProvider('a')).views, [
      _bills,
      _inbox,
    ]);
  });

  test('a refresh while one runs is the same', () async {
    await settled();
    server.http.requests.clear();
    final notifier = container.read(savedViewsNotifierProvider('a').notifier);
    await Future.wait([notifier.refresh(), notifier.refresh()]);
    expect(
      server.requests.where((r) => r.path == 'saved_views/'),
      hasLength(1),
    );
  });

  test('a changed setting shows other views in the sidebar', () async {
    await settled();
    server.settings = {
      'sidebar_views_visible_ids': [2],
    };
    await container.read(savedViewsNotifierProvider('a').notifier).refresh();
    expect(container.read(savedViewsNotifierProvider('a')).sidebar, [_taxes]);
  });

  test('each account has its own', () async {
    await settled();
    server.views = [_taxes];
    server.settings = const {};
    final other = await settled('b');
    expect(other.views, [_taxes]);
    expect(other.settings, const ViewSettings());
    expect(container.read(savedViewsNotifierProvider('a')).views, hasLength(3));
  });

  group('one view', () {
    Future<SavedView> view(int id) {
      final provider = savedViewProvider((accountId: 'a', viewId: id));
      container.listen(provider, (_, _) {});
      return container.read(provider.future);
    }

    test('is there once the views are known', () async {
      expect(await view(9), _inbox);
    });

    test('comes from the device before the server answers', () async {
      await cache();
      server.before = (_) => Completer<void>().future;
      expect(await view(4), _bills);
    });

    test('is gone if the server does not have it', () async {
      await expectLater(view(30), throwsA(isA<ViewGoneException>()));
    });

    test('fails offline when the device does not have it', () async {
      server.instead = (path, _) => throw const SocketException('offline');
      await expectLater(view(4), throwsA(isA<NoConnectionException>()));
    });
  });
}
