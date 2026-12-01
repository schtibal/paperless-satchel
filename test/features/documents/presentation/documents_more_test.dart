import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_documents_server.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// More documents while scrolling.
/// Not the search box, which scrolls its text.
final _browser = find.descendant(
  of: find.byType(CustomScrollView),
  matching: find.byType(Scrollable),
);

void main() {
  late FakeDocumentsServer server;
  late FakeViews views;

  setUp(() => server = FakeDocumentsServer(manyDocuments(230)));

  List<Override> overrides(DocumentsView view) => [
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
    ),
    server.override,
    viewsOverride(views = FakeViews.both(view)),
    correspondentNamesOverride(),
    documentTagsProvider.overrideWith((ref, id) => Stream.value(fakeTags)),
    thumbnailProvider.overrideWith((ref, key) => const Stream.empty()),
  ];

  Future<void> pump(
    WidgetTester tester,
    DocumentsView view, {
    Size size = phone,
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      overrides: overrides(view),
      settle: settle,
    );
  }

  ScrollPosition position(WidgetTester tester) =>
      tester.state<ScrollableState>(_browser).position;

  Future<void> scroll(
    WidgetTester tester,
    double distance, {
    bool settle = true,
  }) async {
    await tester.drag(find.byType(CustomScrollView), Offset(0, -distance));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump();
    }
  }

  /// Scrolls until there is no more.
  Future<void> scrollToEnd(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await scroll(tester, 20000);
    }
  }

  /// Where the document can be seen, if it can.
  bool isVisible(WidgetTester tester, int id) {
    final text = find.text('Document $id');
    if (text.evaluate().isEmpty) return false;
    final window = tester.getRect(find.byType(CustomScrollView));
    final rect = tester.getRect(text);
    return rect.top >= window.top && rect.bottom <= window.bottom;
  }

  /// The first document that can be seen.
  int first(WidgetTester tester) => [
    for (var id = 1; id <= 230; id++)
      if (isVisible(tester, id)) id,
  ].first;

  final indicator = find.byWidgetPredicate(
    (widget) =>
        widget is CircularProgressIndicator &&
        widget.semanticsLabel == _l10n.loadingMore,
  );

  for (final view in DocumentsView.values) {
    for (final size in [phone, tablet, const Size(320, 568)]) {
      testWidgets('all can be reached, ${view.name}, $size', (tester) async {
        await pump(tester, view, size: size);
        await scrollToEnd(tester);
        expect(server.pages, [1, 2, 3, 4, 5]);
        expect(isVisible(tester, 230), isTrue);
        expect(indicator, findsNothing);
        expect(position(tester).extentAfter, 0);
      });
    }

    testWidgets('a small first page fills a large window, ${view.name}', (
      tester,
    ) async {
      await pump(tester, view, size: const Size(3000, 4400));
      expect(server.pages.take(2), [1, 2]);
      expect(
        position(tester).extentAfter > 2 * position(tester).viewportDimension ||
            server.pages.last == 5,
        isTrue,
      );
    });
  }

  testWidgets('are not fetched far from the end', (tester) async {
    await pump(tester, DocumentsView.compact);
    expect(position(tester).extentAfter, greaterThan(3 * phone.height));
    expect(server.pages, [1]);
    await scroll(tester, 300);
    expect(server.pages, [1]);
  });

  testWidgets('are fetched before the end can be seen', (tester) async {
    await pump(tester, DocumentsView.compact);
    final distance =
        position(tester).extentAfter - 2.5 * position(tester).viewportDimension;
    await scroll(tester, distance);
    expect(server.pages, [1, 2]);
    expect(isVisible(tester, 50), isFalse);
  });

  testWidgets('the list does not move when they arrive', (tester) async {
    await pump(tester, DocumentsView.list);
    final answered = Completer<void>();
    server.before = (_) => answered.future;
    await scroll(tester, position(tester).extentAfter - 900, settle: false);
    expect(server.pages, [1, 2, 3]);
    final offset = position(tester).pixels;
    answered.complete();
    await tester.pumpAndSettle();
    expect(position(tester).pixels, offset);
    expect(position(tester).extentAfter, greaterThan(900));
  });

  testWidgets('a fling goes on when they arrive', (tester) async {
    await pump(tester, DocumentsView.list);
    final answered = Completer<void>();
    server.before = (_) => answered.future;
    await scroll(tester, position(tester).extentAfter - 1500, settle: false);
    await tester.fling(
      find.byType(CustomScrollView),
      const Offset(0, -100),
      3000,
    );
    await tester.pump(const Duration(milliseconds: 20));
    final before = position(tester).pixels;
    answered.complete();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(position(tester).extentAfter, greaterThan(2000));
    await tester.pump(const Duration(milliseconds: 100));
    expect(position(tester).pixels, greaterThan(before + 100));
    expect(position(tester).isScrollingNotifier.value, isTrue);
    await tester.pumpAndSettle();
  });

  for (final view in DocumentsView.values) {
    testWidgets('an indicator at the end while they load, ${view.name}', (
      tester,
    ) async {
      server.before = (page) => page == 1 ? null : Completer<void>().future;
      await pump(tester, view);
      await scroll(tester, 30000, settle: false);
      expect(indicator, findsOneWidget);
      final last = tester.getRect(find.text('Document 50'));
      expect(tester.getRect(indicator).top, greaterThan(last.bottom));
      expect(tester.getRect(indicator).bottom, lessThanOrEqualTo(phone.height));
      expect(find.text('Document 50'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      // It moves.
      expect(tester.binding.hasScheduledFrame, isTrue);
    });

    testWidgets('a failure can be tried again, ${view.name}', (tester) async {
      server.instead = (page) => page == 1 ? null : answer(500, '{}');
      await pump(tester, view);
      await scroll(tester, 30000);
      expect(find.text(_l10n.moreDocumentsError), findsOneWidget);
      expect(indicator, findsNothing);
      expect(isVisible(tester, 50), isTrue);

      // Not on its own.
      await scroll(tester, -3000);
      await scroll(tester, 30000);
      expect(server.pages, [1, 2]);

      server.instead = null;
      await tester.tap(find.text(_l10n.retry));
      await tester.pumpAndSettle();
      expect(server.pages.take(3), [1, 2, 2]);
      expect(find.text(_l10n.moreDocumentsError), findsNothing);
      await scrollToEnd(tester);
      expect(isVisible(tester, 230), isTrue);
      expect(server.pages, [1, 2, 2, 3, 4, 5]);
    });
  }

  testWidgets('says when the server cannot be reached', (tester) async {
    await pump(tester, DocumentsView.compact);
    server.before = (_) => throw const SocketException('private');
    await scroll(tester, 30000);
    expect(find.text(_l10n.documentsErrorConnection), findsOneWidget);
    expect(find.text(_l10n.retry), findsOneWidget);
  });

  testWidgets('an indicator that cannot be seen does not move', (tester) async {
    await pump(tester, DocumentsView.compact);
    server.before = (_) => Completer<void>().future;
    await scroll(tester, position(tester).extentAfter - 1500, settle: false);
    expect(server.pages, [1, 2]);
    // This ends only without animations.
    await tester.pumpAndSettle();
  });

  for (final view in [DocumentsView.compact, DocumentsView.thumbnails]) {
    testWidgets('that shift to the next page are there once, ${view.name}', (
      tester,
    ) async {
      await pump(tester, view);
      server.documents = [...manyDocuments(4, first: 900), ...server.documents];
      await scrollToEnd(tester);
      expect(isVisible(tester, 230), isTrue);
      expect(tester.takeException(), isNull);
      await scroll(tester, -position(tester).maxScrollExtent);
      for (var id = 1; id <= 230; id++) {
        await tester.scrollUntilVisible(
          find.text('Document $id'),
          100,
          scrollable: _browser,
        );
        expect(find.text('Document $id'), findsOneWidget);
      }
    });

    testWidgets('a page that is gone is the end, ${view.name}', (tester) async {
      await pump(tester, view);
      server.documents = server.documents.take(30).toList();
      await scrollToEnd(tester);
      expect(server.pages, [1, 2]);
      expect(isVisible(tester, 50), isTrue);
      expect(indicator, findsNothing);
      expect(find.text(_l10n.retry), findsNothing);
    });
  }

  testWidgets('a page with nothing new is followed by the next', (
    tester,
  ) async {
    await pump(tester, DocumentsView.compact);
    server.documents = [...manyDocuments(50, first: 900), ...server.documents];
    await scroll(tester, 30000);
    expect(server.pages.take(3), [1, 2, 3]);
  });

  testWidgets('the place is kept when the device is turned', (tester) async {
    await pump(tester, DocumentsView.list);
    await scroll(tester, 2500);
    await scroll(tester, 2500);
    final top = first(tester);
    expect(top, greaterThan(50));
    final pages = server.pages.length;
    tester.setWindow(const Size(915, 412));
    await tester.pumpAndSettle();
    expect(isVisible(tester, top) || isVisible(tester, top + 1), isTrue);
    expect(server.pages, hasLength(pages));
  });

  testWidgets('a change of view keeps them, and the place', (tester) async {
    await pump(tester, DocumentsView.compact);
    await scroll(tester, 2500);
    await scroll(tester, 2500);
    await scroll(tester, 2500);
    final pages = server.pages;
    final top = first(tester);
    expect(top, greaterThan(50));
    await views.choose(DocumentsView.list, landscape: false);
    await tester.pumpAndSettle();
    // The whole of the first is shown, also of one that was partly hidden.
    expect(first(tester), anyOf(top, top - 1));
    expect(server.pages.take(pages.length), pages);
    expect(server.pages.toSet(), hasLength(server.pages.length));
  });

  testWidgets('thousands can be scrolled', (tester) async {
    server.documents = manyDocuments(3000);
    await pump(tester, DocumentsView.list);
    for (var i = 0; i < 100; i++) {
      await scroll(tester, 20000);
    }
    expect(server.pages, hasLength(60));
    expect(isVisible(tester, 3000), isTrue);
    // Only those near the window.
    expect(
      find.byType(InkWell, skipOffstage: false).evaluate().length,
      lessThan(60),
    );
  });

  testWidgets('are read out', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, DocumentsView.compact);
    final answered = Completer<void>();
    server
      ..before = ((_) => answered.future)
      ..instead = (_) => answer(500, '{}');
    await scroll(tester, 30000, settle: false);
    expect(indicator, findsOneWidget);
    answered.complete();
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text(_l10n.moreDocumentsError)),
      matchesSemantics(label: _l10n.moreDocumentsError, isLiveRegion: true),
    );
    expect(
      tester.getSemantics(find.text(_l10n.retry)),
      isSemantics(label: _l10n.retry, isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  final content = {
    ...fakeDocumentText,
    'Jan 1, 2026',
    for (final document in manyDocuments(230)) document.title,
  };

  for (final view in DocumentsView.values) {
    group('while more load, ${view.name},', () {
      testLayouts(
        () => const DocumentsPage(accountId: 'a'),
        overrides: () => overrides(view),
        open: (tester) async {
          await tester.pumpAndSettle();
          server.before = (_) => Completer<void>().future;
          for (var i = 0; i < 3; i++) {
            await scroll(tester, 30000, settle: false);
          }
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
        },
        content: content,
      );
    });

    group('after a failure, ${view.name},', () {
      testLayouts(
        () => const DocumentsPage(accountId: 'a'),
        overrides: () => overrides(view),
        open: (tester) async {
          server.instead = (_) => answer(500, '{}');
          for (var i = 0; i < 3; i++) {
            await scroll(tester, 30000);
          }
          expect(find.byType(TextButton), findsOneWidget);
        },
        content: content,
      );
    });
  }
}
