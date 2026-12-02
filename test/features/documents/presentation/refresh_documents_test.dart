import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_documents_server.dart';
import '../../../support/fake_lock.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/planned_timer.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// Asking the server for the documents again.
void main() {
  late FakeDocumentsServer server;
  late AccountDatabase database;
  late FakeLock lock;
  late DateTime now;

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    server = FakeDocumentsServer(manyDocuments(120));
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    lock = FakeLock(const AppLockState(loaded: true));
    now = DateTime.utc(2026, 12, 3, 12);
  });

  List<Override> overrides([DocumentsView view = DocumentsView.list]) => [
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
    ),
    ...server.recordingOverrides({'a': database}),
    viewsOverride(FakeViews.both(view)),
    correspondentNamesOverride(),
    documentTagsProvider.overrideWith((ref, id) => Stream.value(fakeTags)),
    thumbnailProvider.overrideWith((ref, key) => const Stream.empty()),
    startTimerProvider.overrideWithValue(planTimer([])),
    lockNotifierProvider.overrideWith(() => lock),
    clockProvider.overrideWithValue(() => now),
  ];

  Future<void> pump(
    WidgetTester tester, [
    DocumentsView view = DocumentsView.list,
  ]) {
    tester.setWindow(phone);
    return tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: overrides(view),
    );
  }

  Future<void> pull(WidgetTester tester) async {
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 500),
      1000,
    );
    await tester.pumpAndSettle();
  }

  /// How often the first page was asked for. Further ones follow by themselves.
  int firstPages() => server.pages.where((page) => page == 1).length;

  /// Later than a quiet refresh is skipped.
  void later() => now = now.add(const Duration(minutes: 1));

  Future<void> resume(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  for (final view in DocumentsView.values) {
    testWidgets('pulling the ${view.name} view refreshes it', (tester) async {
      await pump(tester, view);
      server.documents = [
        manyDocuments(1, first: 500).single.copyWith(
          title: 'Added on the server',
          added: DateTime.utc(2027),
        ),
        ...server.documents,
      ];
      await pull(tester);

      expect(firstPages(), 2);
      expect(find.text('Added on the server'), findsOneWidget);
    });
  }

  testWidgets('pulling shows an indicator with a label', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    server.before = (_) => Completer<void>().future;
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, 500),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.bySemanticsLabel(_l10n.refreshingDocuments), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a short list can be pulled too', (tester) async {
    server.documents = manyDocuments(2);
    await pump(tester);
    await pull(tester);

    expect(firstPages(), 2);
  });

  testWidgets('pulling offline says so at once', (tester) async {
    await pump(tester);
    server.instead = (_) => throw const SocketException('off');
    await pull(tester);

    expect(find.text('Document 1'), findsOneWidget);
    expect(find.text(_l10n.documentsOffline), findsOneWidget);
  });

  testWidgets('coming back to the app refreshes quietly', (tester) async {
    await pump(tester);
    later();
    await resume(tester);

    expect(firstPages(), 2);
    expect(find.byType(RefreshProgressIndicator), findsNothing);
  });

  testWidgets('coming back soon after the last answer asks for nothing', (
    tester,
  ) async {
    await pump(tester);
    await resume(tester);

    expect(firstPages(), 1);
  });

  testWidgets('coming back to a locked app refreshes after the unlock', (
    tester,
  ) async {
    await pump(tester);
    later();
    lock.become(
      const AppLockState(
        loaded: true,
        period: LockPeriod.onStartup,
        locked: true,
      ),
    );
    await resume(tester);
    expect(firstPages(), 1);

    lock.become(const AppLockState(loaded: true, period: LockPeriod.onStartup));
    await tester.pumpAndSettle();
    expect(firstPages(), 2);
  });

  for (final keys in [
    [LogicalKeyboardKey.f5],
    [LogicalKeyboardKey.controlLeft, LogicalKeyboardKey.keyR],
  ]) {
    testWidgets('${keys.last.keyLabel} refreshes', (tester) async {
      await pump(tester);
      for (final key in keys) {
        await tester.sendKeyDownEvent(key);
      }
      for (final key in keys.reversed) {
        await tester.sendKeyUpEvent(key);
      }
      await tester.pumpAndSettle();

      expect(firstPages(), 2);
    });
  }

  testWidgets('screen readers offer to refresh', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final owner = tester
        .renderObject(find.byType(DocumentsPage))
        .owner!
        .semanticsOwner!;
    final owning = <SemanticsNode>[];
    bool visit(SemanticsNode node) {
      if (node.getSemanticsData().customSemanticsActionIds?.isNotEmpty ??
          false) {
        owning.add(node);
      }
      node.visitChildren(visit);
      return true;
    }

    visit(owner.rootSemanticsNode!);
    // The deepest has it as its own.
    final node = owning.last;
    final action = node.getSemanticsData().customSemanticsActionIds!.single;
    expect(
      CustomSemanticsAction.getAction(action)!.label,
      _l10n.refreshDocuments,
    );

    owner.performAction(node.id, SemanticsAction.customAction, action);
    await tester.pumpAndSettle();
    expect(firstPages(), 2);
    semantics.dispose();
  });

  testLayouts(
    () => const DocumentsPage(accountId: 'a'),
    overrides: overrides,
    open: (tester) async {
      await tester.pumpAndSettle();
      server.before = (_) => Completer<void>().future;
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 500),
        1000,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    },
    settle: false,
    content: {
      for (var id = 1; id <= 20; id++) 'Document $id',
      'Jan 1, 2026',
      ...fakeCorrespondents.values,
      for (final tag in fakeTags.values) tag.name,
    },
  );
}
