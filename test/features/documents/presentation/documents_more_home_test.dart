import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents_server.dart';
import '../../../support/fake_start.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// Documents of further pages, in the whole app.
void main() {
  late FakeDocumentsServer server;
  late FakeStart start;
  late GoRouter router;

  Future<void> pump(WidgetTester tester, Size size) async {
    server = FakeDocumentsServer(manyDocuments(230));
    (:start, :router, lock: _) = await tester.pumpHome(size, documents: server);
  }

  Finder browser() => find.descendant(
    of: find.byType(DocumentsPage),
    matching: find.byType(CustomScrollView),
  );

  double offset(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(of: browser(), matching: find.byType(Scrollable)),
      )
      .position
      .pixels;

  Future<void> scrollTo(WidgetTester tester, int id) async {
    await tester.scrollUntilVisible(
      find.text('Document $id'),
      400,
      scrollable: find.descendant(
        of: browser(),
        matching: find.byType(Scrollable),
      ),
      maxScrolls: 500,
    );
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
  }

  for (final size in [phone, tablet]) {
    testWidgets('can be opened, and closing leads back, $size', (tester) async {
      await pump(tester, size);
      await scrollTo(tester, 170);
      final before = offset(tester);
      final pages = server.pages;
      expect(pages.length, greaterThanOrEqualTo(4));

      await tester.tap(find.text('Document 170'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentPage), findsOneWidget);
      expect(find.text(_l10n.documentNotFound), findsNothing);
      expect(find.text('Document 170'), findsOneWidget);
      await tester.tap(find.byTooltip(_l10n.documentInfo));
      await tester.pumpAndSettle();
      expect(find.text('Document 170'), findsNWidgets(2));
      await back(tester);
      await back(tester);

      expect(find.byType(DocumentPage), findsNothing);
      expect(offset(tester), before);
      expect(find.text('Document 170'), findsOneWidget);
      expect(server.pages, pages);
    });

    testWidgets('are there after another page of the menu, $size', (
      tester,
    ) async {
      await pump(tester, size);
      await scrollTo(tester, 170);
      final before = offset(tester);
      final pages = server.pages;
      router.go(AppPaths.menuEntry('a', AppPaths.settings));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentsPage), findsNothing);
      await back(tester);
      expect(offset(tester), before);
      expect(find.text('Document 170'), findsOneWidget);
      expect(server.pages, pages);
    });

    testWidgets('that arrive meanwhile are there afterwards, $size', (
      tester,
    ) async {
      await pump(tester, size);
      final last = server.pages.last;
      final answered = Completer<void>();
      server.before = (page) => page > last ? answered.future : null;
      await scrollTo(tester, last * 50 - 25);
      expect(server.pages.last, last + 1);
      await tester.tap(find.text('Document ${last * 50 - 25}'));
      // Until the viewer is there.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      answered.complete();
      await tester.pumpAndSettle();
      expect(find.byType(DocumentPage), findsOneWidget);
      await back(tester);
      await scrollTo(tester, last * 50 + 5);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the viewer stays on one when the device is turned', (
    tester,
  ) async {
    await pump(tester, phone);
    await scrollTo(tester, 120);
    final pages = server.pages;
    await tester.tap(find.text('Document 120'));
    await tester.pumpAndSettle();
    tester.setWindow(const Size(915, 412));
    await tester.pumpAndSettle();
    expect(find.text('Document 120'), findsOneWidget);
    tester.setWindow(phone);
    await tester.pumpAndSettle();
    await back(tester);
    expect(find.text('Document 120'), findsOneWidget);
    expect(server.pages, pages);
  });

  for (final (name, state) in [
    ('another account', LoggedIn(fakeAccount('b'))),
    ('logging out', LoginNeeded(fakeAccount('a'))),
  ]) {
    testWidgets('are cancelled by $name', (tester) async {
      await pump(tester, phone);
      server.before = (page) => page > 1 ? Completer<void>().future : null;
      await tester.drag(browser(), const Offset(0, -2000));
      await tester.pump();
      await tester.pump();
      expect(server.pages, [1, 2]);
      start.become(state);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(server.cancelled, contains(2));
    });
  }
}
