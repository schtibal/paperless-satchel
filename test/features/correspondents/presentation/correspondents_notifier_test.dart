import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_notifier.dart';

import '../../../support/fake_correspondents_server.dart';
import '../../../support/fake_http_client.dart';

void main() {
  late FakeCorrespondentsServer server;
  late Map<String, AccountDatabase> databases;
  late ProviderContainer container;
  late List<CorrespondentsState> states;

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    server = FakeCorrespondentsServer(manyCorrespondents(600));
    databases = {
      for (final id in ['a', 'b'])
        id: AccountDatabase(NativeDatabase.memory(), accountId: id),
    };
    states = [];
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        apiClientProvider.overrideWith((ref, id) async {
          final client = ApiClient(
            serverUrl: Uri.parse('https://docs.example.com/$id'),
            httpClient: server.client,
            token: 'token',
          );
          ref.onDispose(client.close);
          return client;
        }),
        accountDatabaseProvider.overrideWith((ref, id) async => databases[id]!),
      ],
    );
    addTearDown(() async {
      container.dispose();
      for (final database in databases.values) {
        await database.close();
      }
    });
  });

  CorrespondentsNotifier notifier([String id = 'a']) =>
      container.read(correspondentsNotifierProvider(id).notifier);

  CorrespondentsState state([String id = 'a']) =>
      container.read(correspondentsNotifierProvider(id));

  ProviderSubscription<CorrespondentsState> open([String id = 'a']) {
    final subscription = container.listen(
      correspondentsNotifierProvider(id),
      (_, state) => states.add(state),
    );
    notifier(id).start(firstCount: 20);
    return subscription;
  }

  Future<void> until(bool Function() condition) async {
    for (var i = 0; i < 400 && !condition(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(condition(), isTrue);
  }

  Future<void> settle([String id = 'a']) => until(() => !state(id).loading);

  /// Fills the cache, and forgets what was asked.
  Future<void> openOnce() async {
    final subscription = open();
    await settle();
    subscription.close();
    await container.pump();
    server.client.requests.clear();
    states.clear();
  }

  List<int> ids(CorrespondentsState state) => [
    for (final item in state.shown) item.id,
  ];

  test('loads first, and asks for nothing before it is started', () async {
    container.listen(correspondentsNotifierProvider('a'), (_, _) {});
    await pumpEventQueue();
    expect(state().loading, isTrue);
    expect(state().isEmpty, isTrue);
    expect(server.asked, isEmpty);
  });

  test('shows the first ones, then the rest', () async {
    open();
    await settle();
    expect(
      {for (final state in states) state.shown.length},
      [20, 250, 500, 600],
    );
    expect(state().complete, isTrue);
    expect(state().isEmpty, isFalse);
    expect(state().error, isNull);
    expect(ids(state()), [for (var id = 1; id <= 600; id++) id]);
  });

  test('is started once', () async {
    open();
    notifier().start(firstCount: 30);
    await settle();
    expect(server.asked.first['page_size'], '20');
    expect(server.asked, hasLength(4));
  });

  test('shows what is on the device at once, and fetches again', () async {
    await openOnce();
    final answered = Completer<void>();
    server.before = (_) => answered.future;
    open();
    await until(() => state().shown.length == 600);
    expect(state().loading, isTrue);

    server.correspondents = [
      for (final item in manyCorrespondents(600))
        if (item.id == 7) item.copyWith(name: 'Zz') else if (item.id != 9) item,
    ];
    answered.complete();
    await settle();
    expect(ids(state()), isNot(contains(9)));
    expect(state().shown.last.name, 'Zz');
    expect(state().shown, hasLength(599));
    expect(server.asked, hasLength(4));
  });

  test('offline, shows what is on the device', () async {
    await openOnce();
    server.instead = (_) => throw const NoConnectionException();
    open();
    await settle();
    expect(state().shown, hasLength(600));
    expect(state().complete, isTrue);
    expect(state().error, isA<ApiException>());
  });

  test('keeps what is loaded when the rest fails, and can retry', () async {
    server.instead = (request) => request == 3 ? answer(500, '') : null;
    open();
    await settle();
    expect(state().error, isA<ServerErrorException>());
    expect(state().shown, hasLength(250));
    expect(state().complete, isFalse);

    notifier().retry();
    expect(state().loading, isTrue);
    expect(state().error, isNull);
    expect(state().shown, hasLength(250));
    await settle();
    expect(state().shown, hasLength(600));
    expect(state().complete, isTrue);
  });

  test('says that it is incomplete when the list keeps changing', () async {
    server.before = (_) {
      if (server.asked.last['page'] == '2') {
        server.correspondents = server.correspondents.sublist(1);
      }
    };
    open();
    await settle();
    expect(state().complete, isFalse);
    expect(state().error, isNull);
    expect(state().shown, isNotEmpty);
  });

  group('a change of sort', () {
    const sort = CorrespondentSort(
      key: CorrespondentSortKey.documentCount,
      descending: true,
    );

    test('holds at once, and fetches again in that order', () async {
      open();
      await settle();
      server.client.requests.clear();
      final answered = Completer<void>();
      server.before = (_) => answered.future;
      notifier().sortBy(sort);
      expect(state().loading, isTrue);
      expect(state().arrangement, 1);
      expect(state().shown, hasLength(600));
      expect(state().shown.first.documentCount, 3);
      expect(state().shown.first.id, 3);

      answered.complete();
      await settle();
      expect(server.asked, hasLength(4));
      expect(server.asked.first['ordering'], '-document_count,name');
      expect(server.asked.first['page_size'], '20');
      expect(state().sort, sort);
    });

    test('cancels a fetch that is running', () async {
      final never = Completer<void>();
      server.before = (request) => request == 2 ? never.future : null;
      open();
      await until(() => server.asked.length == 2);
      final aborted = server.client.aborted;
      notifier().sortBy(sort);
      await settle();
      expect(server.client.aborted, greaterThan(aborted));
      expect(server.asked, hasLength(2 + 4));
      expect(state().error, isNull);
      expect(state().shown, hasLength(600));
    });

    test('shows the cached ones when it fails', () async {
      open();
      await settle();
      server.instead = (_) => answer(500, '');
      notifier().sortBy(sort);
      await settle();
      expect(state().shown.first.id, 3);
      expect(state().shown, hasLength(600));
      expect(state().error, isA<ServerErrorException>());
    });

    test('to the same is none', () async {
      open();
      await settle();
      notifier().sortBy(const CorrespondentSort());
      expect(state().loading, isFalse);
      expect(state().arrangement, 0);
      expect(server.asked, hasLength(4));
    });
  });

  group('a change of filter', () {
    const filter = CorrespondentFilter(name: 'NAME 000', minCount: 2);

    test('holds at once, and fetches all again', () async {
      open();
      await settle();
      server.client.requests.clear();
      notifier().filterBy(filter);
      expect(state().loading, isTrue);
      expect(state().arrangement, 1);
      expect(ids(state()), [2, 3, 6, 7]);
      await settle();
      expect(server.asked, hasLength(4));
      for (final query in server.asked) {
        expect(
          query.keys,
          unorderedEquals([
            'ordering', 'last_correspondence', 'page', 'page_size', //
          ]),
        );
      }
      expect(ids(state()), [2, 3, 6, 7]);
    });

    test('adds matches as they come', () async {
      container.listen(
        correspondentsNotifierProvider('a'),
        (_, state) => states.add(state),
      );
      notifier().filterBy(const CorrespondentFilter(name: '06'));
      notifier().start(firstCount: 20);
      await settle();
      expect(
        {for (final state in states) state.shown.length},
        [0, 1, 13, 15, 17],
      );
      expect(state().isEmpty, isFalse);
    });

    test('can be cleared, and find nothing', () async {
      open();
      await settle();
      notifier().filterBy(const CorrespondentFilter(name: 'nobody'));
      expect(state().shown, isEmpty);
      expect(state().isEmpty, isFalse);
      notifier().filterBy(const CorrespondentFilter());
      expect(state().shown, hasLength(600));
      await settle();
    });
  });

  test('closing the page cancels, and nothing more arrives', () async {
    final answered = Completer<void>();
    server.before = (request) => request == 2 ? answered.future : null;
    final subscription = open();
    await until(() => server.asked.length == 2);
    final aborted = server.client.aborted;
    subscription.close();
    await container.pump();
    await pumpEventQueue();
    expect(server.client.aborted, greaterThan(aborted));
    answered.complete();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(server.asked, hasLength(2));
    final rows = await databases['a']!
        .select(databases['a']!.correspondents)
        .get();
    expect(rows, hasLength(20));
  });

  test('a login that ends cancels, and the next one starts again', () async {
    final answered = Completer<void>();
    server.before = (request) => request == 2 ? answered.future : null;
    open();
    await until(() => server.asked.length == 2);
    server.before = null;
    container.invalidate(apiClientProvider('a'));
    await container.pump();
    await until(() => server.asked.length > 2);
    await settle();
    expect(state().shown, hasLength(600));
    expect(state().error, isNull);
  });

  test('each account has its own', () async {
    open();
    await settle();
    server.correspondents = const [
      Correspondent(id: 1, name: 'Other', documentCount: 0),
    ];
    server.client.requests.clear();
    open('b');
    expect(state('b').isEmpty, isTrue);
    await settle('b');
    expect(state('b').shown.single.name, 'Other');
    expect(state().shown, hasLength(600));
    expect(server.client.requests.single.url.path, startsWith('/b/api/'));
  });

  test('an account that is logged out has an error', () async {
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        apiClientProvider.overrideWith((ref, id) => throw Exception('out')),
        accountDatabaseProvider.overrideWith((ref, id) async => databases[id]!),
      ],
    );
    addTearDown(container.dispose);
    container.listen(correspondentsNotifierProvider('a'), (_, _) {});
    container
        .read(correspondentsNotifierProvider('a').notifier)
        .start(firstCount: 20);
    CorrespondentsState state() =>
        container.read(correspondentsNotifierProvider('a'));
    await until(() => !state().loading);
    expect(state().error, isNotNull);
    expect(state().isEmpty, isTrue);
  });
}
