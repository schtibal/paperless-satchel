import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/correspondents/presentation/all_correspondents_notifier.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/presentation/all_tags_notifier.dart';
import 'package:paperless_satchel/shared/reconnect.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

import '../support/fake_correspondents_server.dart';
import '../support/fake_http_client.dart';
import '../support/fake_tags_server.dart';
import '../support/planned_timer.dart';
import '../support/recording_client.dart';

void main() {
  late FakeTagsServer server;
  late FakeCorrespondentsServer correspondents;
  late Map<String, AccountDatabase> databases;
  late ProviderContainer container;
  late http.Client httpClient;
  late List<PlannedTimer> planned;

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    planned = [];
    server = FakeTagsServer(manyTags(600));
    correspondents = FakeCorrespondentsServer(manyCorrespondents(300));
    httpClient = server.client;
    databases = {
      for (final id in ['a', 'b'])
        id: AccountDatabase(NativeDatabase.memory(), accountId: id),
    };
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        apiClientProvider.overrideWith((ref, id) async {
          final client = recordingClient(
            httpClient,
            databases[id]!,
            server: 'https://docs.example.com/$id',
          );
          ref.onDispose(client.close);
          return client;
        }),
        accountDatabaseProvider.overrideWith((ref, id) async => databases[id]!),
        startTimerProvider.overrideWithValue(planTimer(planned)),
      ],
    );
    addTearDown(() async {
      container.dispose();
      for (final database in databases.values) {
        await database.close();
      }
    });
  });

  WholeListState<DocumentTag> state([String id = 'a']) =>
      container.read(allTagsNotifierProvider(id));

  ProviderSubscription<WholeListState<DocumentTag>> open([String id = 'a']) =>
      container.listen(allTagsNotifierProvider(id), (_, _) {});

  void retry() => container.read(allTagsNotifierProvider('a').notifier).retry();

  Future<void> until(bool Function() condition) async {
    for (var i = 0; i < 400 && !condition(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(condition(), isTrue);
  }

  Future<void> settle([String id = 'a']) => until(() => !state(id).loading);

  /// Fills the cache.
  Future<void> openOnce() async {
    final subscription = open();
    await settle();
    subscription.close();
    await container.pump();
    server.client.requests.clear();
  }

  test('loads at first', () {
    open();
    expect(state(), const WholeListState<DocumentTag>());
  });

  test('has all after a while', () async {
    open();
    await settle();
    expect(state().items, unorderedEquals(server.tags));
    expect(state().complete, isTrue);
    expect(state().error, isNull);
  });

  test('has the first ones while the rest is on the way', () async {
    final rest = Completer<void>();
    server.before = (request) => request == 2 ? rest.future : null;
    open();
    await until(() => state().items.length == 250);
    expect(state().loading, isTrue);
    expect(state().complete, isFalse);
    rest.complete();
    await settle();
    expect(state().items, hasLength(600));
  });

  test('has what is on the device first, and then what is new', () async {
    await openOnce();
    final answered = Completer<void>();
    server
      ..tags = manyTags(100)
      ..before = (_) => answered.future;
    open();
    await until(() => state().items.isNotEmpty);
    expect(state().items, hasLength(600));
    expect(state().complete, isTrue);
    expect(state().loading, isTrue);
    answered.complete();
    await settle();
    expect(state().items, hasLength(100));
  });

  test(
    'keeps what is on the device when it fails, and can try again',
    () async {
      await openOnce();
      server.instead = (_) => answer(500, '{}');
      open();
      await settle();
      expect(state().items, hasLength(600));
      expect(state().complete, isTrue);
      expect(state().error, isA<ServerErrorException>());

      server
        ..instead = null
        ..tags = manyTags(5);
      retry();
      expect(state().loading, isTrue);
      expect(state().error, isNull);
      await settle();
      expect(state().items, hasLength(5));
    },
  );

  test('is retrieved again later when the connection fails', () async {
    await openOnce();
    server.instead = (_) => throw const SocketException('offline');
    final subscription = open();
    await settle();
    expect(state().error, isA<NoConnectionException>());
    expect(planned.single.delay, const Duration(seconds: 10));

    server
      ..instead = null
      ..tags = manyTags(5);
    planned.single.fire();
    await settle();
    expect(state().items, hasLength(5));
    expect(state().error, isNull);

    subscription.close();
    await container.pump();
    expect(planned.single.isActive, isFalse);
  });

  test('is not retried later after other failures', () async {
    server.instead = (_) => answer(500, '{}');
    open();
    await settle();

    expect(planned, isEmpty);
  });

  test('stops retrying when nobody looks', () async {
    server.instead = (_) => throw const SocketException('offline');
    final subscription = open();
    await settle();
    subscription.close();
    await container.pump();

    expect(planned.single.isActive, isFalse);
  });

  test('is not complete when the first retrieval ends half way', () async {
    server.instead = (request) => request == 2 ? answer(500, '{}') : null;
    open();
    await settle();
    expect(state().items, hasLength(250));
    expect(state().complete, isFalse);
    expect(state().error, isA<ServerErrorException>());
  });

  test('is not complete when the list keeps changing', () async {
    server.before = (request) {
      server.tags = manyTags(600 - request);
    };
    open();
    await settle();
    expect(state().complete, isFalse);
    expect(state().error, isNull);
  });

  test('is empty for a user who may not see it, also the cache', () async {
    await openOnce();
    server.instead = (_) => answer(403, '{}');
    open();
    await settle();
    expect(
      state(),
      const WholeListState<DocumentTag>(loading: false, complete: true),
    );
  });

  test('is given up when nobody looks', () async {
    server.before = (_) => Completer<void>().future;
    final subscription = open();
    await until(() => server.client.requests.isNotEmpty);
    subscription.close();
    await container.pump();
    await pumpEventQueue();
    expect(server.client.aborted, 1);
  });

  test('is retrieved again after another login', () async {
    open();
    await settle();
    server
      ..client.requests.clear()
      ..tags = manyTags(3);
    container.invalidate(apiClientProvider('a'));
    await until(() => state().items.length == 3 && !state().loading);
  });

  test('is of one account', () async {
    await openOnce();
    server.before = (_) => Completer<void>().future;
    open('b');
    await until(() => server.client.requests.isNotEmpty);
    expect(state('b').items, isEmpty);
    expect(server.client.requests.single.url.path, '/b/api/tags/');
  });

  test('can be of correspondents, apart from those of their page', () async {
    httpClient = correspondents.client;
    final provider = allCorrespondentsNotifierProvider('a');
    container.listen(provider, (_, _) {});
    await until(() => !container.read(provider).loading);
    expect(
      container.read(provider).items,
      unorderedEquals(correspondents.correspondents),
    );
    expect(correspondents.asked.first['page_size'], '250');
  });
}
