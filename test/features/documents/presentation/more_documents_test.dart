import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';

import '../../../support/fake_documents_server.dart';
import '../../../support/fake_http_client.dart';

/// The pages after the first.
void main() {
  const query = DocumentsQuery('a');
  final provider = documentsNotifierProvider(query);

  late FakeDocumentsServer server;
  late ProviderContainer container;

  setUp(() {
    server = FakeDocumentsServer(manyDocuments(120));
    container = ProviderContainer(retry: noRetry, overrides: [server.override]);
    addTearDown(container.dispose);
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

  Future<void> more() async {
    notifier().fetchMore();
    await pumpEventQueue();
  }

  test('come one after another, until there are no more', () async {
    await start();
    expect(ids(), range(1, 50));
    expect(list().hasMore, isTrue);
    await more();
    expect(ids(), range(1, 100));
    expect(list().hasMore, isTrue);
    await more();
    expect(ids(), range(1, 120));
    expect(list().hasMore, isFalse);
    expect(list().loadingMore, isFalse);
    await more();
    expect(server.pages, [1, 2, 3]);
  });

  test('are not asked for when the first is all', () async {
    server.documents = manyDocuments(50);
    await start();
    expect(list().hasMore, isFalse);
    await more();
    expect(server.pages, [1]);
  });

  test('are not asked for before the first has arrived', () async {
    final answered = Completer<void>();
    server.before = (_) => answered.future;
    container.listen(provider, (_, _) {});
    await pumpEventQueue();
    await more();
    notifier().retryMore();
    answered.complete();
    await pumpEventQueue();
    expect(server.pages, [1]);
    expect(ids(), range(1, 50));
  });

  test('are fetched one at a time', () async {
    await start();
    final answered = Completer<void>();
    server.before = (_) => answered.future;
    notifier().fetchMore();
    expect(list().loadingMore, isTrue);
    expect(ids(), range(1, 50));
    await more();
    notifier().retryMore();
    await pumpEventQueue();
    expect(server.pages, [1, 2]);
    answered.complete();
    await pumpEventQueue();
    expect(list().loadingMore, isFalse);
    expect(ids(), range(1, 100));
  });

  test('are of the same correspondent', () async {
    final provider = documentsNotifierProvider(
      const DocumentsQuery('a', correspondentId: 3),
    );
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    container.read(provider.notifier).fetchMore();
    await pumpEventQueue();
    expect(
      [
        for (final request in server.http.requests)
          request.url.queryParameters['correspondent__id'],
      ],
      ['3', '3'],
    );
  });

  group('after a failure', () {
    Future<void> fail() async {
      await start();
      server.instead = (_) => answer(500, '{}');
      await more();
    }

    test('are only tried again when asked to', () async {
      await fail();
      expect(ids(), range(1, 50));
      expect(list().error, isA<ServerErrorException>());
      expect(list().loadingMore, isFalse);
      expect(list().hasMore, isTrue);
      await more();
      expect(server.pages, [1, 2]);
    });

    test('can be fetched after all', () async {
      await fail();
      server.instead = null;
      final answered = Completer<void>();
      server.before = (_) => answered.future;
      notifier().retryMore();
      expect(list().error, isNull);
      expect(list().loadingMore, isTrue);
      answered.complete();
      await pumpEventQueue();
      expect(ids(), range(1, 100));
      expect(list().error, isNull);
      await more();
      expect(ids(), range(1, 120));
      expect(server.pages, [1, 2, 2, 3]);
    });

    test('can fail again', () async {
      await fail();
      notifier().retryMore();
      await pumpEventQueue();
      expect(server.pages, [1, 2, 2]);
      expect(list().error, isA<ServerErrorException>());
      expect(list().loadingMore, isFalse);
    });
  });

  test('a retry without a failure does nothing', () async {
    await start();
    notifier().retryMore();
    await pumpEventQueue();
    expect(server.pages, [1]);
  });

  group('when documents', () {
    test('are added, none is there twice', () async {
      await start();
      server.documents = [...manyDocuments(3, first: 900), ...server.documents];
      await more();
      expect(ids(), range(1, 97));
      await more();
      expect(ids(), range(1, 120));
      expect(list().hasMore, isFalse);
    });

    test('are added by the page, the next ones are still fetched', () async {
      await start();
      server.documents = [
        ...manyDocuments(50, first: 900),
        ...server.documents,
      ];
      await more();
      expect(ids(), range(1, 50));
      expect(list().hasMore, isTrue);
      await more();
      expect(ids(), range(1, 100));
    });

    test('are deleted, a page that is gone is the end', () async {
      await start();
      server.documents = server.documents.take(40).toList();
      await more();
      expect(server.pages, [1, 2]);
      expect(ids(), range(1, 50));
      expect(list().hasMore, isFalse);
      expect(list().error, isNull);
      expect(list().loadingMore, isFalse);
      await more();
      expect(server.pages, [1, 2]);
    });

    test('come twice in a page, they are there once', () async {
      await start();
      server.documents = [
        ...server.documents.take(60),
        ...server.documents.skip(50).take(10),
      ];
      await more();
      expect(ids(), range(1, 60));
    });
  });

  test('start again with the first', () async {
    await start();
    await more();
    container.invalidate(provider);
    await container.read(provider.future);
    expect(ids(), range(1, 50));
    await more();
    expect(ids(), range(1, 100));
    expect(server.pages, [1, 2, 1, 2]);
  });

  test('that are late do not belong to a new list', () async {
    await start();
    final answered = Completer<void>();
    server.before = (page) => page == 2 ? answered.future : null;
    notifier().fetchMore();
    await pumpEventQueue();
    container.invalidate(provider);
    await container.read(provider.future);
    answered.complete();
    await pumpEventQueue();
    expect(ids(), range(1, 50));
    expect(list().loadingMore, isFalse);
    expect(server.cancelled, [2]);
  });

  test('are cancelled when nobody looks any more', () async {
    final looking = container.listen(provider, (_, _) {});
    await container.read(provider.future);
    server.before = (_) => Completer<void>().future;
    notifier().fetchMore();
    await pumpEventQueue();
    expect(server.pages, [1, 2]);
    looking.close();
    await pumpEventQueue();
    expect(server.cancelled, [2]);
  });

  test('are cancelled by logging out', () async {
    var loggedIn = true;
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        // As the real one, without storage.
        apiClientProvider.overrideWith((ref, id) async {
          if (!loggedIn) throw const NotLoggedInException();
          final client = server.client(id);
          ref.onDispose(client.close);
          return client;
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    server.before = (_) => Completer<void>().future;
    container.read(provider.notifier).fetchMore();
    await pumpEventQueue();
    expect(server.pages, [1, 2]);
    loggedIn = false;
    container.invalidate(apiClientProvider);
    await pumpEventQueue();
    expect(server.cancelled, [2]);
    expect(container.read(provider).error, isA<NotLoggedInException>());
  });

  test('titles stay out of logs', () async {
    await start();
    expect('${list()}', isNot(contains('Document 1')));
  });
}
