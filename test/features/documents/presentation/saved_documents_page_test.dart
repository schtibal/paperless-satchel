import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/shared/list_notice.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_documents_server.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/planned_timer.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// The browser with documents that were saved before.
void main() {
  late FakeDocumentsServer server;
  late AccountDatabase database;
  late List<PlannedTimer> planned;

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
  });

  List<Override> overrides() => [
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
    ),
    ...server.recordingOverrides({'a': database}),
    viewsOverride(FakeViews.both(DocumentsView.list)),
    correspondentNamesOverride(),
    documentTagsProvider.overrideWith((ref, id) => Stream.value(fakeTags)),
    thumbnailProvider.overrideWith((ref, key) => const Stream.empty()),
    startTimerProvider.overrideWithValue(planTimer(planned)),
  ];

  /// Saves the documents of the server, as a visit before.
  Future<void> saved(WidgetTester tester) =>
      tester.runAsync(() => saveDocuments(database, server.documents));

  Future<void> pump(WidgetTester tester, {bool settle = true}) {
    tester.setWindow(phone);
    return tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: overrides(),
      settle: settle,
    );
  }

  /// Holds the answers until the result is completed.
  Completer<void> hold() {
    final answer = Completer<void>();
    server.before = (_) => answer.future;
    return answer;
  }

  final loading = find.byWidgetPredicate(
    (widget) =>
        widget is CircularProgressIndicator &&
        widget.semanticsLabel == _l10n.loading,
  );

  bool isVisible(WidgetTester tester, String title) {
    final text = find.text(title);
    if (text.evaluate().isEmpty) return false;
    final window = tester.getRect(find.byType(CustomScrollView));
    final rect = tester.getRect(text);
    return rect.top >= window.top && rect.bottom <= window.bottom;
  }

  int firstVisible(WidgetTester tester) => [
    for (var id = 1; id <= 230; id++)
      if (isVisible(tester, 'Document $id')) id,
  ].first;

  testWidgets('are shown without waiting for the server', (tester) async {
    await saved(tester);
    hold();
    await pump(tester);

    expect(find.text('Document 1'), findsOneWidget);
    expect(loading, findsNothing);
  });

  testWidgets('change in place when the server answers', (tester) async {
    await saved(tester);
    final answer = hold();
    await pump(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    final first = firstVisible(tester);
    server.documents = [
      for (final document in manyDocuments(120))
        document.id == first
            ? document.copyWith(title: 'Changed on the server')
            : document,
    ];

    answer.complete();
    await tester.pumpAndSettle();
    expect(isVisible(tester, 'Changed on the server'), isTrue);
    expect(loading, findsNothing);
  });

  testWidgets('without any, the server is waited for', (tester) async {
    hold();
    await pump(tester, settle: false);
    await tester.pump(const Duration(seconds: 2));

    expect(loading, findsOneWidget);
  });

  testWidgets('more are requested near the end of what is confirmed', (
    tester,
  ) async {
    server.documents = manyDocuments(230);
    await saved(tester);
    await pump(tester);

    for (var i = 0; i < 20 && !server.pages.contains(3); i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(server.pages, [1, 2, 3]);
    // Long before the end of what is saved.
    expect(firstVisible(tester), lessThan(100));
  });

  group('when the server cannot be reached', () {
    setUp(() async {
      server
        ..documents = manyDocuments(3)
        ..instead = (_) => throw const SocketException('off');
      await saveDocuments(database, server.documents);
    });

    testWidgets('say so below them', (tester) async {
      await pump(tester);

      expect(find.text('Document 1'), findsOneWidget);
      expect(find.text(_l10n.documentsOffline), findsOneWidget);
    });

    testWidgets('can be retried', (tester) async {
      await pump(tester);
      server.instead = null;
      await tester.tap(find.text(_l10n.retry));
      await tester.pumpAndSettle();

      expect(find.text(_l10n.documentsOffline), findsNothing);
      expect(server.pages.last, 1);
    });

    testWidgets('are updated when the connection is back', (tester) async {
      await pump(tester);
      expect(find.text(_l10n.documentsOffline), findsOneWidget);
      server.instead = null;
      planned.single.fire();
      await tester.pumpAndSettle();

      expect(find.text(_l10n.documentsOffline), findsNothing);
    });

    testLayouts(
      () => const DocumentsPage(accountId: 'a'),
      overrides: overrides,
      open: (tester) async {
        expect(find.byType(ListNotice), findsOneWidget);
      },
      content: {
        for (var id = 1; id <= 3; id++) 'Document $id',
        'Jan 1, 2026',
        ...fakeCorrespondents.values,
        for (final tag in fakeTags.values) tag.name,
      },
    );
  });

  testWidgets('other failures say that they were not updated', (tester) async {
    await saved(tester);
    server.instead = (_) => answer(500, '{}');
    await pump(tester);

    expect(find.text(_l10n.documentsNotUpdated), findsOneWidget);
    expect(planned, isEmpty);
  });
}
