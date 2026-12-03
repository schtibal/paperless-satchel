import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/document_rows.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';

import '../../../support/fake_documents.dart';
import '../../../support/pump_app.dart';

const _names = DocumentNames(
  correspondents: fakeCorrespondents,
  tags: fakeTags,
);

/// What the fake view shows: the ASN, or nothing for a document without one.
String? _details(DocumentSummary document) => switch (document.id) {
  7 => 'ASN 42 · Invoice',
  _ => null,
};

void main() {
  late DocumentsScrollController controller;

  setUp(() => controller = DocumentsScrollController());
  tearDown(() => controller.dispose());

  Future<void> pump(
    WidgetTester tester,
    DocumentsView view, {
    ViewFields? fields,
  }) => tester.pumpApp(
    Scaffold(
      body: DocumentsBrowser(
        accountId: 'a',
        list: DocumentsList(documents: fakeDocuments),
        names: _names,
        view: view,
        controller: controller,
        onOpen: (_) {},
        onMore: () {},
        onRetry: () {},
        onRefresh: () async {},
        fields: fields,
      ),
    ),
    overrides: [
      thumbnailProvider.overrideWith((ref, key) => const Stream.empty()),
    ],
  );

  group('in the list', () {
    testWidgets('the fields replace the date and the correspondent', (
      tester,
    ) async {
      await pump(
        tester,
        DocumentsView.list,
        fields: const ViewFields(details: _details, showTags: true),
      );
      expect(find.text('ASN 42 · Invoice'), findsOneWidget);
      expect(find.text('Nov 24, 2026'), findsNothing);
      expect(find.text('Northwind Energy'), findsNothing);
      expect(find.text('Tax'), findsOneWidget);
    });

    testWidgets('tags only when the view shows them', (tester) async {
      await pump(
        tester,
        DocumentsView.list,
        fields: const ViewFields(details: _details, showTags: false),
      );
      expect(find.text('Tax'), findsNothing);
    });

    testWidgets('rows are as high as the browser places them', (tester) async {
      await pump(
        tester,
        DocumentsView.list,
        fields: const ViewFields(details: _details, showTags: false),
      );
      final rows = find.byType(InkWell);
      final first = tester.getSize(rows.at(0)).height;
      final second = tester.getSize(rows.at(1)).height;
      // The first has a line of details, the second none.
      expect(first, greaterThan(second));
      final places = tester
          .widget<DocumentRows>(find.byType(DocumentRows))
          .places;
      expect(places.heightOf(0), first);
      expect(places.heightOf(1), second);
      expect(tester.takeException(), isNull);
    });

    testWidgets('without fields, as before', (tester) async {
      await pump(tester, DocumentsView.list);
      expect(find.text('Nov 24, 2026'), findsOneWidget);
      expect(find.text('Northwind Energy'), findsOneWidget);
      expect(find.text('Tax'), findsOneWidget);
    });
  });

  for (final view in [DocumentsView.compact, DocumentsView.thumbnails]) {
    testWidgets('in the ${view.name} view the fields replace the date', (
      tester,
    ) async {
      await pump(
        tester,
        view,
        fields: const ViewFields(details: _details, showTags: true),
      );
      expect(find.text('ASN 42 · Invoice'), findsOneWidget);
      expect(find.text('Nov 24, 2026'), findsNothing);
      expect(find.text('Oct 5, 2026'), findsNothing);
      expect(find.text('Tax'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
