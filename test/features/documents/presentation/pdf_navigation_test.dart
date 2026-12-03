import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/link_address.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/link_dialog.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_pdf_view.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

const _outline = [
  PdfOutlineEntry(
    'Chapter one',
    page: 2,
    children: [PdfOutlineEntry('Section', page: 4)],
  ),
  PdfOutlineEntry('Nowhere'),
];

/// Links, outline and search in the viewer, with the stand-in for the PDF.
void main() {
  late List<Uri> opened;

  setUp(() {
    opened = [];
    FakePdfView.outlineEntries = const [];
    addTearDown(() => FakePdfView.outlineEntries = const []);
  });

  Widget page() => const DocumentPage(accountId: 'a', documentId: 7);

  Future<void> pump(WidgetTester tester, {Size size = phone}) {
    tester.setWindow(size);
    return tester.pumpApp(
      page(),
      overrides: [
        documentsOverride(),
        ...pdfOverrides(),
        linkLauncherProvider.overrideWithValue((address) async {
          opened.add(address);
          return true;
        }),
      ],
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  group('a reference', () {
    testWidgets('goes to its page, and back', (tester) async {
      await pump(tester);
      tester.pdfState.touch(const PageTarget(5));
      await tester.pumpAndSettle();
      expect(tester.pdfState.calls, ['page 5']);
      expect(find.text(_l10n.documentBackToPage(1)), findsOneWidget);

      await tap(tester, find.text(_l10n.documentBackToPage(1)));
      expect(tester.pdfState.calls, ['page 5', 'page 1']);
      expect(find.textContaining('Back to page'), findsNothing);
    });

    testWidgets('the button does not cover the page number', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pump(tester, size: const Size(320, 568));
      tester.pdfState.touch(const PageTarget(5));
      await tester.pumpAndSettle();
      final back = tester.getRect(
        find.ancestor(
          of: find.text(_l10n.documentBackToPage(1)),
          matching: find.byType(FilledButton),
        ),
      );
      final number = tester.getRect(
        find.ancestor(
          of: find.text(_l10n.documentPage(5, 12)),
          matching: find.byType(InkWell),
        ),
      );
      expect(back.overlaps(number), isFalse);
    });

    testWidgets('after several in a row, back goes one by one', (tester) async {
      await pump(tester);
      tester.pdfState.touch(const PageTarget(5));
      await tester.pumpAndSettle();
      tester.pdfState.touch(const PageTarget(9));
      await tester.pumpAndSettle();
      await tap(tester, find.text(_l10n.documentBackToPage(5)));
      expect(find.text(_l10n.documentBackToPage(1)), findsOneWidget);
    });

    testWidgets('to a page that does not exist does nothing', (tester) async {
      await pump(tester);
      tester.pdfState.touch(const PageTarget(40));
      await tester.pumpAndSettle();
      expect(tester.pdfState.calls, isEmpty);
      expect(find.textContaining('Back to page'), findsNothing);
    });

    testWidgets('the system back action does not go back in the document', (
      tester,
    ) async {
      await pump(tester);
      tester.pdfState.touch(const PageTarget(5));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.pdfState.calls, ['page 5']);
    });
  });

  group('going to a page', () {
    testWidgets('the page number asks for one', (tester) async {
      await pump(tester);
      await tap(tester, find.text(_l10n.documentPage(1, 12)));
      await tester.enterText(find.byType(TextField), '7');
      await tap(tester, find.text(_l10n.documentGo));
      expect(tester.pdfState.calls, ['page 7']);
      expect(find.text(_l10n.documentBackToPage(1)), findsOneWidget);
    });

    testWidgets('the page number stays small, with a label of its own', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      final number = find.text(_l10n.documentPage(1, 12));
      final button = find.ancestor(of: number, matching: find.byType(InkWell));
      expect(tester.getSize(button).height, lessThan(64));
      expect(tester.getSemantics(number).rect.height, lessThan(64));
      semantics.dispose();
    });

    testWidgets('a page that does not exist is refused', (tester) async {
      await pump(tester);
      await tap(tester, find.text(_l10n.documentPage(1, 12)));
      await tester.enterText(find.byType(TextField), '13');
      await tap(tester, find.text(_l10n.documentGo));
      expect(tester.pdfState.calls, isEmpty);
      expect(find.text(_l10n.documentPageRange(12)), findsOneWidget);
    });
  });

  group('the outline', () {
    testWidgets('is offered when there is one', (tester) async {
      await pump(tester);
      expect(find.byTooltip(_l10n.documentOutline), findsNothing);

      FakePdfView.outlineEntries = _outline;
      await pump(tester);
      expect(find.byTooltip(_l10n.documentOutline), findsOneWidget);
    });

    testWidgets('shows its levels, and an entry goes there', (tester) async {
      FakePdfView.outlineEntries = _outline;
      await pump(tester);
      await tap(tester, find.byTooltip(_l10n.documentOutline));
      final chapter = tester.getTopLeft(find.text('Chapter one'));
      final section = tester.getTopLeft(find.text('Section'));
      expect(section.dx, greaterThan(chapter.dx));

      await tap(tester, find.text('Section'));
      expect(tester.pdfState.calls, ['page 4']);
      expect(find.text('Chapter one'), findsNothing);
      expect(find.text(_l10n.documentBackToPage(1)), findsOneWidget);
    });

    testWidgets('an entry that leads nowhere cannot be chosen', (tester) async {
      FakePdfView.outlineEntries = _outline;
      await pump(tester);
      await tap(tester, find.byTooltip(_l10n.documentOutline));
      await tap(tester, find.text('Nowhere'));
      expect(tester.pdfState.calls, isEmpty);
    });
  });

  testWidgets('a web link asks, then opens', (tester) async {
    await pump(tester);
    tester.pdfState.touch(AddressTarget(Uri.parse('https://example.com/a')));
    await tester.pumpAndSettle();
    expect(find.text('example.com'), findsOneWidget);
    expect(opened, isEmpty);
    await tap(tester, find.text(_l10n.linkOpen));
    expect(opened, [Uri.parse('https://example.com/a')]);
  });

  group('search', () {
    Future<void> openSearch(WidgetTester tester) =>
        tap(tester, find.byTooltip(_l10n.documentSearch));

    testWidgets('searches from the page shown while typing', (tester) async {
      await pump(tester);
      tester.pdfState.touch(const PageTarget(3));
      await tester.pumpAndSettle();
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'bill');
      await tester.pump();
      expect(tester.pdfState.calls.last, 'search bill from 3');
    });

    testWidgets('Ctrl+F opens it', (tester) async {
      await pump(tester, size: tablet);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('says which match of how many', (tester) async {
      await pump(tester);
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'bill');
      tester.pdfState.found(
        const PdfSearchState(active: true, count: 17, current: 2),
      );
      await tester.pumpAndSettle();
      expect(find.text(_l10n.documentSearchCount(3, 17)), findsOneWidget);

      tester.pdfState.found(
        const PdfSearchState(
          active: true,
          count: 1000,
          current: 0,
          limitReached: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(_l10n.documentSearchCountMore(1, 1000)), findsOneWidget);
    });

    testWidgets('next and previous, by buttons and keys', (tester) async {
      await pump(tester, size: tablet);
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'bill');
      tester.pdfState.found(
        const PdfSearchState(active: true, count: 3, current: 0),
      );
      await tester.pumpAndSettle();
      tester.pdfState.calls.clear();
      await tap(tester, find.byTooltip(_l10n.documentSearchNext));
      await tap(tester, find.byTooltip(_l10n.documentSearchPrevious));
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.f3);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.f3);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(tester.pdfState.calls, [
        'next',
        'previous',
        'next',
        'next',
        'previous',
        'previous',
      ]);
    });

    testWidgets('says when nothing is found, or there is no text', (
      tester,
    ) async {
      await pump(tester);
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'zzz');
      tester.pdfState.found(const PdfSearchState(active: true));
      await tester.pumpAndSettle();
      expect(find.text(_l10n.documentSearchNone), findsOneWidget);

      tester.pdfState.found(const PdfSearchState(active: true, noText: true));
      await tester.pumpAndSettle();
      expect(find.text(_l10n.documentSearchNoText), findsOneWidget);
    });

    testWidgets('shows progress while it searches', (tester) async {
      await pump(tester);
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'bill');
      tester.pdfState.found(
        const PdfSearchState(active: true, searching: true, progress: 0.4),
      );
      await tester.pump();
      expect(find.bySemanticsLabel(_l10n.documentSearching), findsOneWidget);
    });

    testWidgets('closing ends the search and keeps the page', (tester) async {
      await pump(tester);
      tester.pdfState.touch(const PageTarget(3));
      await tester.pumpAndSettle();
      await openSearch(tester);
      await tester.enterText(find.byType(TextField), 'bill');
      await tap(tester, find.byTooltip(_l10n.documentSearchClose));
      expect(find.byType(TextField), findsNothing);
      expect(tester.pdfState.calls.last, 'end');
      expect(tester.pdfState.calls, isNot(contains('page 1')));
    });

    testWidgets('Escape and the back action close it first', (tester) async {
      await pump(tester, size: tablet);
      await openSearch(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);

      await openSearch(tester);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(DocumentPage), findsOneWidget);
    });
  });

  testLayouts(
    page,
    overrides: () => [
      documentsOverride(),
      ...pdfOverrides(),
      linkLauncherProvider.overrideWithValue((_) async => true),
    ],
    open: (tester) async {
      // The texts are those of the pseudo-locale.
      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'bill');
      tester.pdfState.found(
        const PdfSearchState(active: true, count: 17, current: 2),
      );
      await tester.pumpAndSettle();
    },
    content: {...fakeDocumentText, 'bill'},
  );
}
