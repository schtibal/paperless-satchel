import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_button.dart';
import 'package:paperless_satchel/features/documents/presentation/filter_line.dart';
import 'package:paperless_satchel/features/search/presentation/search_box.dart';
import 'package:paperless_satchel/features/search/presentation/search_results.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_documents_server.dart';
import '../../../support/fake_search.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// Searching in the whole app.
void main() {
  late FakeDocumentsServer server;
  late Home home;

  setUp(() => server = FakeDocumentsServer(manyDocuments(120)));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// Narrow windows have an icon first.
  Future<void> openSearch(WidgetTester tester) async {
    final icon = find.byTooltip(_l10n.search);
    if (icon.evaluate().isNotEmpty) await tap(tester, icon);
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pumpAndSettle();
  }

  Future<void> pump(WidgetTester tester, Size size) async {
    home = await tester.pumpHome(size, documents: server);
  }

  Future<void> search(WidgetTester tester, Size size, String text) async {
    await pump(tester, size);
    await openSearch(tester);
    await type(tester, text);
  }

  Future<bool> back(WidgetTester tester) async {
    final handled = await home.router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  /// go_router leaves the parameters there after Back. They say nothing then.
  String place() => home.router.routerDelegate.currentConfiguration.uri.path;

  String path() => '${home.router.routerDelegate.currentConfiguration.uri}';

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

  List<String> searches() => [
    for (final request in server.http.requests)
      ?request.url.queryParameters['text'],
  ];

  group('the box', () {
    testWidgets('is behind an icon in a narrow window', (tester) async {
      await pump(tester, phone);
      expect(find.byType(SearchBox), findsNothing);
      await openSearch(tester);
      expect(find.byType(SearchBox), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
      expect(find.byType(DocumentsViewButton), findsNothing);
      await tap(tester, find.byTooltip(_l10n.closeSearch));
      expect(find.byType(SearchBox), findsNothing);
      expect(find.byType(DocumentsViewButton), findsOneWidget);
    });

    testWidgets('is in the bar of a wide window', (tester) async {
      await pump(tester, tablet);
      expect(find.byType(SearchBox), findsOneWidget);
      expect(find.byTooltip(_l10n.search), findsNothing);
      expect(find.byType(DocumentsViewButton), findsOneWidget);
    });

    testWidgets('is at the end of a wide bar', (tester) async {
      await pump(tester, tablet);
      expect(
        tester.getTopLeft(find.byType(DocumentsViewButton)).dx -
            tester.getTopRight(find.byType(SearchBox)).dx,
        inInclusiveRange(0, 24),
      );
    });

    testWidgets('is read out apart from the title', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, tablet);
      final box = tester.getSemantics(find.byType(EditableText));
      expect(box, isSemantics(isTextField: true, isHeader: false));
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.bySemanticsLabel(_l10n.menuDocuments),
        ),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('has a button whose label says that it closes', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, phone);
      await openSearch(tester);
      expect(find.bySemanticsLabel('Back'), findsNothing);
      expect(
        tester.getSemantics(find.byType(EditableText)),
        isSemantics(isTextField: true, isHeader: false),
      );
      semantics.dispose();
    });

    testWidgets('keeps its text when the device is turned', (tester) async {
      await search(tester, const Size(800, 400), 'document 11');
      tester.setWindow(const Size(400, 800));
      await tester.pumpAndSettle();
      bool focused() => tester
          .widget<EditableText>(find.byType(EditableText))
          .focusNode
          .hasFocus;
      expect(find.text('document 11'), findsOneWidget);
      expect(find.byType(SearchResults), findsOneWidget);
      expect(focused(), isTrue);
      tester.setWindow(const Size(800, 400));
      await tester.pumpAndSettle();
      expect(find.text('document 11'), findsOneWidget);
      expect(focused(), isTrue);
    });
  });

  for (final size in [phone, tablet]) {
    group('at $size', () {
      testWidgets('results need three characters', (tester) async {
        await search(tester, size, 'do');
        expect(find.byType(SearchResults), findsNothing);
        expect(searches(), isEmpty);
        await type(tester, 'doc');
        expect(find.byType(SearchResults), findsOneWidget);
        expect(
          find.text(_l10n.searchSection(_l10n.menuDocuments, 120)),
          findsOneWidget,
        );
        await type(tester, 'document 12');
        expect(
          find.text(_l10n.searchSection(_l10n.menuDocuments, 2)),
          findsOneWidget,
        );
        await type(tester, 'do');
        expect(find.byType(SearchResults), findsNothing);
        expect(searches(), ['doc', 'document 12']);
      });

      testWidgets('clearing the box shows the documents as they were', (
        tester,
      ) async {
        await pump(tester, size);
        await tester.drag(browser(), const Offset(0, -700));
        await tester.pumpAndSettle();
        final before = offset(tester);
        expect(before, greaterThan(0));
        await openSearch(tester);
        await type(tester, 'doc');
        expect(find.byTooltip(_l10n.clearSearch), findsOneWidget);
        await tap(tester, find.byTooltip(_l10n.clearSearch));
        expect(find.byType(SearchResults), findsNothing);
        expect(offset(tester), before);
        expect(find.byType(SearchBox), findsOneWidget);
        expect(find.byTooltip(_l10n.clearSearch), findsNothing);
      });

      testWidgets('Back closes the results, then leads to the dashboard', (
        tester,
      ) async {
        await pump(tester, size);
        await tester.drag(browser(), const Offset(0, -700));
        await tester.pumpAndSettle();
        final before = offset(tester);
        await openSearch(tester);
        await type(tester, 'doc');
        expect(await back(tester), isTrue);
        expect(find.byType(SearchResults), findsNothing);
        expect(offset(tester), before);
        expect(find.text('doc'), findsNothing);
        expect(await back(tester), isTrue);
        expect(find.byType(DashboardPage), findsOneWidget);
      });

      testWidgets('Escape closes the results', (tester) async {
        await search(tester, size, 'doc');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(SearchResults), findsNothing);
        expect(find.text('doc'), findsNothing);
      });

      testWidgets('a document opens, and Back returns to the results', (
        tester,
      ) async {
        await search(tester, size, 'document 11');
        await tap(tester, find.text(_l10n.searchSection(_l10n.menuTags, 0)));
        for (final close in [
          () => back(tester),
          () => tap(tester, find.byTooltip(_l10n.closeDocument)),
        ]) {
          await tap(tester, find.text('Document 111'));
          expect(find.byType(DocumentPage), findsOneWidget);
          expect(find.text('Document 111'), findsOneWidget);
          expect(find.text(_l10n.documentNotFound), findsNothing);
          await close();
          expect(find.byType(DocumentPage), findsNothing);
          expect(find.byType(SearchResults), findsOneWidget);
          expect(find.text('document 11'), findsOneWidget);
          expect(find.text(_l10n.noTagsMatch), findsNothing);
        }
        expect(searches(), ['document 11']);
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isFalse,
        );
      });

      testWidgets('all documents that match are shown in the browser', (
        tester,
      ) async {
        await search(tester, size, 'document 1');
        await tap(tester, find.text(_l10n.searchShowDocuments(32)));
        expect(find.byType(SearchResults), findsNothing);
        expect(find.text(_l10n.filteredByText('document 1')), findsOneWidget);
        expect(Uri.parse(path()).path, '/accounts/a/matching');
        expect(find.text('Document 10'), findsOneWidget);
        expect(find.text('Document 2'), findsNothing);
        // They were there already.
        expect(searches(), ['document 1']);

        await tap(tester, find.text('Document 10'));
        expect(find.byType(DocumentPage), findsOneWidget);
        await back(tester);
        expect(find.text(_l10n.filteredByText('document 1')), findsOneWidget);
        await back(tester);
        expect(find.byType(SearchResults), findsOneWidget);
        expect(place(), '/accounts/a');
      });

      testWidgets('further pages of those that match are fetched', (
        tester,
      ) async {
        await search(tester, size, 'document');
        await tap(tester, find.text(_l10n.searchShowDocuments(120)));
        await tester.scrollUntilVisible(
          find.text('Document 115'),
          400,
          scrollable: find.descendant(
            of: browser(),
            matching: find.byType(Scrollable),
          ),
          maxScrolls: 200,
        );
        expect(searches(), ['document', 'document', 'document']);
      });

      testWidgets('a tag closes the results and filters', (tester) async {
        await search(tester, size, 'tax');
        await tap(tester, find.text('Tax'));
        expect(path(), '/accounts/a/matching?tag=5');
        expect(find.text(_l10n.filteredByTag('Tax')), findsOneWidget);
        expect(find.byType(SearchResults), findsNothing);
        expect(find.text('Document 3'), findsOneWidget);
        expect(find.text('Document 1'), findsNothing);
        await back(tester);
        expect(find.byType(SearchResults), findsNothing);
        expect(find.text('Document 1'), findsOneWidget);
        expect(find.byType(FilterLine), findsNothing);
      });

      testWidgets('a correspondent filters, and the filter can be removed', (
        tester,
      ) async {
        await search(tester, size, 'northwind');
        await tap(tester, find.text('Northwind Energy'));
        expect(path(), '/accounts/a/matching?correspondent=3');
        expect(
          find.text(_l10n.filteredByCorrespondent('Northwind Energy')),
          findsOneWidget,
        );
        expect(find.text('Document 2'), findsOneWidget);
        expect(find.text('Document 1'), findsNothing);
        await tap(tester, find.byTooltip(_l10n.removeFilter));
        expect(place(), '/accounts/a');
        expect(find.text('Document 1'), findsOneWidget);
      });

      testWidgets('another filter replaces the first', (tester) async {
        await search(tester, size, 'tax');
        await tap(tester, find.text('Tax'));
        await openSearch(tester);
        await type(tester, 'northwind');
        await tap(tester, find.text('Northwind Energy'));
        expect(path(), '/accounts/a/matching?correspondent=3');
        expect(find.byType(SearchResults), findsNothing);
        expect(find.text(_l10n.filteredByTag('Tax')), findsNothing);
        expect(
          find.text(_l10n.filteredByCorrespondent('Northwind Energy')),
          findsOneWidget,
        );
        expect(await back(tester), isTrue);
        expect(place(), '/accounts/a');
      });

      testWidgets('choosing the filter that is set shows its documents', (
        tester,
      ) async {
        await search(tester, size, 'tax');
        await tap(tester, find.text('Tax'));
        await openSearch(tester);
        await type(tester, 'tax');
        await tap(tester, find.text('Tax').last);
        expect(find.byType(SearchResults), findsNothing);
        expect(path(), '/accounts/a/matching?tag=5');

        await openSearch(tester);
        await type(tester, 'document');
        await tap(tester, find.text(_l10n.searchShowDocuments(120)));
        await openSearch(tester);
        await type(tester, 'document');
        await tap(tester, find.text(_l10n.searchShowDocuments(120)));
        expect(find.byType(SearchResults), findsNothing);
      });

      testWidgets('a document found above a filter opens', (tester) async {
        await search(tester, size, 'tax');
        await tap(tester, find.text('Tax'));
        await openSearch(tester);
        await type(tester, 'document 11');
        await tap(tester, find.text('Document 111'));
        expect(find.byType(DocumentPage), findsOneWidget);
        expect(find.text(_l10n.documentNotFound), findsNothing);
        await tap(tester, find.byTooltip(_l10n.closeDocument));
        expect(find.byType(SearchResults), findsOneWidget);
        await back(tester);
        expect(find.text(_l10n.filteredByTag('Tax')), findsOneWidget);
      });

      testWidgets('the back button of filtered documents leads to all', (
        tester,
      ) async {
        await search(tester, size, 'tax');
        await tap(tester, find.text('Tax'));
        await tap(tester, find.byTooltip('Back'));
        expect(place(), '/accounts/a');
      });

      testWidgets('another account has no search', (tester) async {
        await search(tester, size, 'doc');
        home.start.become(LoggedIn(fakeAccount('b')));
        await tester.pumpAndSettle();
        expect(find.byType(SearchResults), findsNothing);
        expect(find.text('doc'), findsNothing);
      });
    });
  }

  for (final size in const [
    Size(320, 568),
    Size(600, 800),
    Size(840, 600),
    Size(888, 600),
    tablet,
  ]) {
    testWidgets('there is room for large text at $size', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await search(tester, size, 'document');
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(_l10n.searchShowDocuments(120)),
        100,
        scrollable: find.descendant(
          of: find.byType(SearchResults),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text(_l10n.searchShowDocuments(120)));
      expect(tester.takeException(), isNull);
      expect(find.text(_l10n.filteredByText('document')), findsOneWidget);
    });
  }

  testWidgets('a keyboard that comes and goes does not move the documents', (
    tester,
  ) async {
    await pump(tester, phone);
    await tester.drag(browser(), const Offset(0, -700));
    await tester.pumpAndSettle();
    final before = offset(tester);
    await openSearch(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await type(tester, 'doc');
    await tap(tester, find.byTooltip(_l10n.closeSearch));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(offset(tester), before);
  });

  testWidgets('tags and correspondents are retrieved when it is opened', (
    tester,
  ) async {
    final tags = FakeAllTags();
    home = await tester.pumpHome(phone, documents: server, tags: tags);
    expect(tags.used, isFalse);
    await openSearch(tester);
    expect(tags.used, isTrue);
    await type(tester, 'doc');
    await type(tester, 'do');
    expect(tags.used, isTrue);
    await tap(tester, find.byTooltip(_l10n.closeSearch));
    expect(tags.used, isFalse);
  });

  testWidgets('no documents match a filter', (tester) async {
    await pump(tester, phone);
    home.router.go('/accounts/a/matching?text=zzz');
    await tester.pumpAndSettle();
    expect(find.text(_l10n.noDocumentsMatch), findsOneWidget);
  });

  testWidgets('a filter without a name says what kind it is', (tester) async {
    await pump(tester, phone);
    home.router.go('/accounts/a/matching?tag=99');
    await tester.pumpAndSettle();
    expect(find.text(_l10n.filteredByUnknownTag), findsOneWidget);
    home.router.go('/accounts/a/matching?correspondent=99');
    await tester.pumpAndSettle();
    expect(find.text(_l10n.filteredByUnknownCorrespondent), findsOneWidget);
  });

  testWidgets('the filter is read out as a line, and not as the page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, phone);
    home.router.go('/accounts/a/matching?tag=5');
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.text(_l10n.filteredByTag('Tax')));
    expect(node.rect.height, lessThan(100));
    semantics.dispose();
  });

  testWidgets('a filter that is none leads to all documents', (tester) async {
    await pump(tester, phone);
    home.router.go('/accounts/a/matching?tag=x');
    await tester.pumpAndSettle();
    expect(place(), '/accounts/a');
    home.router.go('/accounts/a/matching/documents/x?tag=5');
    await tester.pumpAndSettle();
    expect(path(), '/accounts/a/matching?tag=5');
  });

  for (final (name, page, text) in [
    ('search', const DocumentsPage(accountId: 'a'), 'tax'),
    ('search without results', const DocumentsPage(accountId: 'a'), ''),
    (
      'documents with a tag',
      const DocumentsPage(accountId: 'a', tagId: 5),
      null,
    ),
  ]) {
    group(name, () {
      testLayouts(
        () => page,
        overrides: () => [
          accountsNotifierProvider.overrideWith(
            () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
          ),
          documentsOverride(),
          ...namesOverrides(),
          viewsOverride(),
          ...searchOverrides(),
        ],
        open: text == null
            ? null
            : (tester) async {
                await tester.tap(find.byIcon(Icons.search));
                await tester.pumpAndSettle();
                tester.view.viewInsets = const FakeViewPadding(bottom: 280);
                await tester.enterText(find.byType(TextField), text);
                await tester.pumpAndSettle();
              },
        content: {...fakeDocumentText, ?text},
      );
    });
  }
}
