import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  const page = DocumentPage(accountId: 'a', documentId: 7);

  Future<void> pump(
    WidgetTester tester, {
    Size size = phone,
    FutureOr<List<DocumentSummary>> Function()? documents,
    Widget page = page,
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      page,
      overrides: [documentsOverride(documents)],
      settle: settle,
    );
  }

  Future<void> tapInfo(WidgetTester tester) async {
    await tester.tap(find.byTooltip(_l10n.documentInfo));
    await tester.pumpAndSettle();
  }

  testWidgets('has a small toolbar with title, close and info', (tester) async {
    await pump(tester);
    expect(find.widgetWithText(AppBar, 'Electricity bill'), findsOneWidget);
    expect(find.byTooltip(_l10n.closeDocument), findsOneWidget);
    expect(find.byTooltip(_l10n.documentInfo), findsOneWidget);
    expect(tester.getSize(find.byType(AppBar)).height, 48);
  });

  for (final size in [phone, uprightTablet, tablet]) {
    testWidgets('has a page of the proper size at $size', (tester) async {
      await pump(tester, size: size);
      expect(find.text(_l10n.documentPlaceholder), findsOneWidget);
      final paper = tester.getSize(find.byKey(const ValueKey('paper')));
      expect(paper.height / paper.width, closeTo(1.414, 0.01));
      expect(paper.width, greaterThan(size.width / 2));
    });
  }

  testWidgets('shows info in a sheet in a narrow window', (tester) async {
    await pump(tester);
    await tapInfo(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Nov 24, 2026'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(DocumentInfo), findsNothing);
    expect(find.byType(DocumentPage), findsOneWidget);
  });

  testWidgets('shows info on the right in a wide window', (tester) async {
    await pump(tester, size: tablet);
    await tapInfo(tester);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Nov 24, 2026'), findsOneWidget);
    expect(tester.getTopRight(find.byType(DocumentInfo)).dx, tablet.width);
    await tapInfo(tester);
    expect(find.byType(DocumentInfo), findsNothing);
  });

  testWidgets('shows info in a sheet when the menu leaves too little room', (
    tester,
  ) async {
    tester.setWindow(uprightTablet);
    await tester.pumpApp(
      const Row(
        children: [
          SizedBox(width: 288),
          Expanded(child: page),
        ],
      ),
      overrides: [documentsOverride()],
    );
    await tapInfo(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('has the menu button when the panel is hidden', (tester) async {
    await pump(tester, size: uprightTablet);
    expect(find.byTooltip(_l10n.showMenu), findsOneWidget);
    expect(find.byTooltip(_l10n.closeDocument), findsOneWidget);
  });

  testWidgets('the end of the page clears the system bar', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 48);
    await pump(tester, size: tablet);
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -5000),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.byKey(const ValueKey('paper'))).dy,
      lessThanOrEqualTo(tablet.height - 48),
    );
  });

  testWidgets('says that a document was not found', (tester) async {
    await pump(
      tester,
      page: const DocumentPage(accountId: 'a', documentId: 99),
    );
    expect(find.text(_l10n.documentNotFound), findsOneWidget);
    expect(find.widgetWithText(AppBar, _l10n.documentTitle), findsOneWidget);
    expect(find.byTooltip(_l10n.closeDocument), findsOneWidget);
    expect(find.byTooltip(_l10n.documentInfo), findsNothing);
  });

  testWidgets('says that it loads', (tester) async {
    await pump(
      tester,
      documents: () => Completer<List<DocumentSummary>>().future,
      settle: false,
    );
    expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
    expect(find.byTooltip(_l10n.closeDocument), findsOneWidget);
  });

  testWidgets('can try again after an error', (tester) async {
    var fails = true;
    await pump(
      tester,
      documents: () =>
          fails ? throw const NoConnectionException() : fakeDocuments,
    );
    expect(find.text(_l10n.documentsErrorConnection), findsOneWidget);
    fails = false;
    await tester.tap(find.text(_l10n.retry));
    await tester.pumpAndSettle();
    expect(find.text(_l10n.documentPlaceholder), findsOneWidget);
  });

  testLayouts(
    () => page,
    overrides: () => [documentsOverride()],
    content: fakeDocumentText,
  );

  group('with info,', () {
    testLayouts(
      () => page,
      overrides: () => [documentsOverride()],
      content: fakeDocumentText,
      open: (tester) async {
        await tester.tap(find.byIcon(Icons.info_outline));
        await tester.pumpAndSettle();
      },
    );
  });
}
