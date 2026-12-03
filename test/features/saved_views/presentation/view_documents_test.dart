import 'dart:io';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';

import '../../../support/fake_documents_server.dart';
import '../../../support/fake_saved_views_server.dart';

/// The views that the server has, for the tests to change.
final _viewsProvider = NotifierProvider<_Views, Map<int, SavedView>>(
  _Views.new,
);

class _Views extends Notifier<Map<int, SavedView>> {
  @override
  Map<int, SavedView> build() => {};

  void set(SavedView view) => state = {...state, view.id: view};
}

/// The documents of a saved view.
void main() {
  const query = DocumentsQuery('a', viewId: 12);
  final provider = documentsNotifierProvider(query);

  late FakeDocumentsServer server;
  late AccountDatabase database;
  late ProviderContainer container;

  ProviderContainer newContainer() {
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        ...server.recordingOverrides({'a': database}),
        savedViewProvider.overrideWith((ref, key) async {
          final view = ref.watch(_viewsProvider)[key.viewId];
          return view ?? (throw const ViewGoneException());
        }),
      ],
    );
    addTearDown(container.dispose);
    container.read(_viewsProvider.notifier).set(tagView(12, 'Taxes', 5));
    return container;
  }

  setUp(() async {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    // In an order that is not that of the browser: added first, first.
    server = FakeDocumentsServer(manyDocuments(180).reversed.toList());
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    // The view is on the device, as after the views were retrieved.
    await database
        .into(database.savedViews)
        .insert(
          SavedViewsCompanion.insert(
            id: const Value(12),
            position: 0,
            definition: '{}',
            retrieved: 0,
          ),
        );
    container = newContainer();
  });

  Future<DocumentsList> start() async {
    container.listen(provider, (_, _) {});
    return container.read(provider.future);
  }

  List<int> ids() => [
    for (final document in container.read(provider).requireValue.documents)
      document.id,
  ];

  /// The documents with tag 5, in the order of the server.
  List<int> tagged() => [
    for (final document in server.documents)
      if (document.tagIds.contains(5)) document.id,
  ];

  test('are asked for with its rules and order, on each page', () async {
    await start();
    container.read(provider.notifier).fetchMore();
    await pumpEventQueue(times: 50);

    expect(server.pages, [1, 2]);
    for (final request in server.http.requests) {
      final asked = request.url.queryParameters;
      expect(asked['tags__id__all'], '5');
      expect(asked['ordering'], '-created,-id');
      expect(asked, isNot(contains('correspondent__id')));
    }
  });

  test('are in the order of the server, page after page', () async {
    await start();
    container.read(provider.notifier).fetchMore();
    await pumpEventQueue(times: 50);
    expect(ids(), tagged());
    expect(ids(), hasLength(60));
  });

  test('a view with a rule that the app does not know shows none', () async {
    container
        .read(_viewsProvider.notifier)
        .set(
          const SavedView(
            id: 12,
            name: 'New',
            filterRules: [FilterRule(99, '1')],
          ),
        );
    await expectLater(start(), throwsA(isA<UnknownFilterRuleException>()));
    expect(server.http.requests, isEmpty);
  });

  test('a view that is gone shows none', () async {
    final gone = documentsNotifierProvider(
      const DocumentsQuery('a', viewId: 30),
    );
    container.listen(gone, (_, _) {});
    await expectLater(
      container.read(gone.future),
      throwsA(isA<ViewGoneException>()),
    );
  });

  test('are kept for the view, and shown offline in its order', () async {
    await start();
    container.read(provider.notifier).fetchMore();
    await pumpEventQueue(times: 50);
    final seen = ids();
    container.dispose();

    server.instead = (_) => throw const SocketException('offline');
    container = newContainer();
    final list = await start();
    expect([for (final document in list.documents) document.id], seen);
    await pumpEventQueue(times: 50);
    expect(ids(), seen);
    expect(container.read(provider).requireValue.refreshError, isNotNull);
  });

  test('a view that changes is asked for again', () async {
    await start();
    server.http.requests.clear();
    container
        .read(_viewsProvider.notifier)
        .set(tagView(12, 'Taxes', 5).copyWith(sortReverse: false));
    await container.read(provider.future);
    await pumpEventQueue(times: 50);
    expect(
      server.http.requests.first.url.queryParameters['ordering'],
      'created,id',
    );
  });

  test('another document list is not changed', () async {
    final all = documentsNotifierProvider(const DocumentsQuery('a'));
    container.listen(all, (_, _) {});
    final list = await container.read(all.future);
    expect(list.documents.first, isA<DocumentSummary>());
    expect(
      server.http.requests.single.url.queryParameters['ordering'],
      '-added,-id',
    );
  });
}
