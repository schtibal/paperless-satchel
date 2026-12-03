import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/view_page.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/fake_field_names.dart';
import '../../../support/fake_saved_views.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  List<Override> overrides({
    Exception? error,
    SavedViewsState? views,
    List<DocumentSummary> documents = const [],
  }) => [
    ...savedViewsOverrides(views: views == null ? null : (_) => views),
    documentsOverride(() {
      if (error != null) throw error;
      return documents.isEmpty ? fakeDocuments : documents;
    }),
    ...namesOverrides(),
    fieldNamesOverride(),
    viewsOverride(),
    thumbnailProvider.overrideWith((ref, key) => const Stream.empty()),
  ];

  Widget page([int viewId = 9]) => ViewPage(accountId: 'a', viewId: viewId);

  Future<void> pump(
    WidgetTester tester, {
    int viewId = 9,
    Exception? error,
    SavedViewsState? views,
  }) => tester.pumpApp(
    page(viewId),
    overrides: overrides(error: error, views: views),
  );

  testWidgets('has the name and icon of the view, and its documents', (
    tester,
  ) async {
    await pump(tester);
    final bar = find.byType(AppBar);
    expect(
      find.descendant(of: bar, matching: find.text('Unpaid')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: bar, matching: find.byIcon(Icons.inbox_outlined)),
      findsOneWidget,
    );
    expect(find.text('Electricity bill'), findsOneWidget);
    // Not the browser, with its search and choice of views.
    expect(find.byType(DocumentsPage), findsNothing);
    expect(find.byTooltip(_l10n.search), findsNothing);
  });

  testWidgets('shows the fields of the view', (tester) async {
    await pump(
      tester,
      viewId: 2,
      views: fakeViewsState.copyWith(
        views: [
          for (final view in fakeSavedViews)
            view.id == 2
                ? view.copyWith(displayFields: ['created', 'correspondent'])
                : view,
        ],
      ),
    );
    expect(find.text('Nov 24, 2026 · Northwind Energy'), findsOneWidget);
    // Not beside the title, nor on its own line.
    expect(find.text('Nov 24, 2026'), findsNothing);
    expect(find.text('Northwind Energy'), findsNothing);
    // Not among the fields.
    expect(find.text('Tax'), findsNothing);
  });

  testWidgets('without fields, those of the browser', (tester) async {
    await pump(tester, viewId: 2);
    expect(find.text('Nov 24, 2026'), findsOneWidget);
    expect(find.text('Northwind Energy'), findsOneWidget);
    expect(find.text('Tax'), findsOneWidget);
  });

  testWidgets('a long name ends with an ellipsis', (tester) async {
    await pump(tester, viewId: 2);
    final title = tester.widget<Text>(
      find.text('Everything about the house, the garden and the garage'),
    );
    expect(title.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a view with an unknown rule says so instead', (tester) async {
    await pump(tester, error: const UnknownFilterRuleException(99));
    expect(find.text(_l10n.savedViewUnknownRule), findsOneWidget);
    expect(find.text('Electricity bill'), findsNothing);
  });

  testWidgets('a view that is gone says so', (tester) async {
    await pump(tester, viewId: 30, error: const ViewGoneException());
    expect(find.text(_l10n.savedViewGone), findsOneWidget);
  });

  testWidgets('without a connection says so, with a retry', (tester) async {
    await pump(tester, error: const NoConnectionException());
    expect(find.text(_l10n.documentsErrorConnection), findsOneWidget);
    expect(find.text(_l10n.retry), findsOneWidget);
  });

  testLayouts(
    page,
    overrides: overrides,
    content: {...fakeDocumentText, 'Unpaid'},
  );
}
