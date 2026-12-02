import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

import '../../../support/fake_documents_server.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/planned_timer.dart';

/// The documents that were retrieved before, shown first.
void main() {
  const query = DocumentsQuery('a');
  final provider = documentsNotifierProvider(query);

  late FakeDocumentsServer server;
  late AccountDatabase database;
  late List<PlannedTimer> planned;
  late ProviderContainer container;
  late DateTime now;

  ProviderContainer newContainer() {
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        ...server.recordingOverrides({'a': database}),
        startTimerProvider.overrideWithValue(planTimer(planned)),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    server = FakeDocumentsServer(manyDocuments(120));
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    planned = [];
    now = DateTime.utc(2026, 12, 3, 12);
    container = newContainer();
  });

  DocumentsList list() => container.read(provider).requireValue;

  DocumentsNotifier notifier() => container.read(provider.notifier);

  List<int> ids() => [for (final document in list().documents) document.id];

  List<int> range(int first, int last) => [
    for (var id = first; id <= last; id++) id,
  ];

  Future<void> start() async {
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
  }

  Future<void> settle() => pumpEventQueue(times: 50);

  /// Saves the documents of [pages] pages, as a visit before.
  Future<void> visit({int pages = 1}) async {
    await start();
    for (var page = 1; page < pages; page++) {
      notifier().fetchMore();
      await settle();
    }
    container.dispose();
    container = newContainer();
    server.http.requests.clear();
  }

  /// Holds the answers until the result is completed.
  Completer<void> hold() {
    final answer = Completer<void>();
    server.before = (_) => answer.future;
    return answer;
  }

  test('are shown before the server answers', () async {
    await visit();
    hold();
    await start();

    expect(ids(), range(1, 50));
    expect(list().refreshing, isTrue);
    expect(list().confirmed, 0);
    expect(list().hasMore, isFalse);
    expect(server.pages, [1]);
  });

  test('are replaced by the first page', () async {
    await visit();
    server.documents = manyDocuments(120)
      ..removeAt(2)
      ..[0] = manyDocuments(1).single.copyWith(title: 'Changed');
    await start();
    await settle();

    expect(ids(), [1, 2, ...range(4, 51)]);
    expect(list().documents.first.title, 'Changed');
    expect(list().refreshing, isFalse);
    expect(list().confirmed, 50);
    expect(list().hasMore, isTrue);
    expect(list().total, 119);
  });

  test('further down stay when the first page arrives', () async {
    await visit(pages: 3);
    await start();
    expect(ids(), range(1, 120));
    await settle();

    expect(ids(), range(1, 120));
    expect(list().confirmed, 50);
  });

  test('of a further page are replaced in its range', () async {
    await visit(pages: 3);
    await start();
    await settle();
    server.documents = manyDocuments(120)..removeAt(59);
    notifier().fetchMore();
    await settle();

    expect(ids(), [...range(1, 59), ...range(61, 120)]);
    expect(list().confirmed, 100);
    expect(server.pages, [1, 2]);
  });

  test('none further down stay after the last page', () async {
    await visit(pages: 3);
    server.documents = manyDocuments(30);
    await start();
    await settle();

    expect(ids(), range(1, 30));
    expect(list().hasMore, isFalse);
  });

  test('no further page is requested while the first is on the way', () async {
    await visit(pages: 3);
    final answer = hold();
    await start();
    notifier().fetchMore();
    await settle();
    expect(server.pages, [1]);

    answer.complete();
    await settle();
    expect(server.pages, [1]);
  });

  test('stay when the first page fails, with why', () async {
    await visit();
    server.instead = (_) => throw const SocketException('offline');
    await start();
    await settle();

    expect(ids(), range(1, 50));
    expect(list().refreshing, isFalse);
    expect(list().refreshError, isA<NoConnectionException>());
    expect(list().hasMore, isFalse);
  });

  test('are refreshed when the connection is back', () async {
    await visit();
    server.instead = (_) => throw const SocketException('offline');
    await start();
    await settle();
    expect(planned.single.delay, const Duration(seconds: 10));

    server.instead = null;
    planned.single.fire();
    await settle();
    expect(list().refreshError, isNull);
    expect(list().confirmed, 50);
  });

  test('without any, a failed first page is tried again later', () async {
    server.instead = (_) => throw const SocketException('offline');
    container.listen(provider, (_, _) {});
    await settle();
    expect(container.read(provider).error, isA<NoConnectionException>());

    server.instead = null;
    planned.single.fire();
    await settle();
    expect(ids(), range(1, 50));
  });

  test('a further page that fails is tried again later', () async {
    await start();
    server.instead = (_) => throw const SocketException('offline');
    notifier().fetchMore();
    await settle();
    expect(list().error, isA<NoConnectionException>());

    server.instead = null;
    planned.single.fire();
    await settle();
    expect(ids(), range(1, 100));
  });

  test('not of a search', () async {
    await visit();
    const search = DocumentsQuery('a', text: 'document');
    hold();
    container.listen(documentsNotifierProvider(search), (_, _) {});
    await settle();

    expect(container.read(documentsNotifierProvider(search)).isLoading, isTrue);
  });

  group('refreshing', () {
    test('requests the first page again, and keeps what is shown', () async {
      await start();
      notifier().fetchMore();
      await settle();
      final answer = hold();
      unawaited(notifier().refresh());
      await settle();
      expect(ids(), range(1, 100));
      expect(list().refreshing, isTrue);

      answer.complete();
      await settle();
      expect(ids(), range(1, 100));
      expect(list().confirmed, 50);
      expect(server.pages.last, 1);
    });

    test('happens once while it is on the way', () async {
      await start();
      hold();
      unawaited(notifier().refresh());
      unawaited(notifier().refresh());
      await settle();

      expect(server.pages, [1, 1]);
    });

    test('completes when the first page has arrived', () async {
      await start();
      final answer = hold();
      var done = false;
      unawaited(notifier().refresh().then((_) => done = true));
      await settle();
      expect(done, isFalse);

      answer.complete();
      await settle();
      expect(done, isTrue);
    });

    test('asked for meanwhile, completes with the running one', () async {
      await start();
      final answer = hold();
      final first = notifier().refresh();
      var done = false;
      unawaited(notifier().refresh().then((_) => done = true));
      await settle();
      expect(done, isFalse);

      answer.complete();
      await first;
      await settle();
      expect(done, isTrue);
      expect(server.pages, [1, 1]);
    });

    test('a quiet one is skipped soon after the first page arrived', () async {
      await start();
      now = now.add(const Duration(seconds: 9));
      await notifier().refresh(quiet: true);
      expect(server.pages, [1]);

      now = now.add(const Duration(seconds: 2));
      await notifier().refresh(quiet: true);
      expect(server.pages, [1, 1]);
    });

    test('one that is not quiet is not skipped', () async {
      await start();
      await notifier().refresh();

      expect(server.pages, [1, 1]);
    });

    test('is given up when the account logs out', () async {
      await start();
      hold();
      unawaited(notifier().refresh());
      await settle();
      container.invalidate(apiClientProvider('a'));
      await settle();

      expect(server.cancelled, [1]);
    });

    test('after a failed first page, starts again', () async {
      server.instead = (_) => answer(500, '{}');
      container.listen(provider, (_, _) {});
      await settle();
      server.instead = null;
      unawaited(notifier().refresh());
      await settle();

      expect(ids(), range(1, 50));
    });

    test('drops a further page that was on the way', () async {
      await start();
      final answer = hold();
      notifier().fetchMore();
      unawaited(notifier().refresh());
      server.documents = manyDocuments(10);
      answer.complete();
      await settle();

      expect(ids(), range(1, 10));
      expect(list().loadingMore, isFalse);
    });
  });
}
