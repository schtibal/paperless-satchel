import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/tag_line.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_views.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

/// The view with text only.
void main() {
  final bill = fakeDocuments.first;

  DocumentSummary other({int? correspondent, List<int> tags = const []}) =>
      DocumentSummary(
        id: 9,
        title: 'Other',
        created: DateTime(2026, 3, 4),
        modified: DateTime.utc(2026, 3, 4),
        added: DateTime.utc(2026, 3, 4),
        correspondentId: correspondent,
        tagIds: tags,
      );

  Future<void> pump(
    WidgetTester tester, {
    List<DocumentSummary>? documents,
    FutureOr<Map<int, String?>> Function()? correspondents,
    FutureOr<Map<int, DocumentTag?>> Function()? tags,
    TextDirection textDirection = TextDirection.ltr,
    Size size = phone,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      const DocumentsPage(accountId: 'a'),
      textDirection: textDirection,
      overrides: [
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
        viewsOverride(FakeViews.both(DocumentsView.list)),
        documentsOverride(() => documents ?? [bill, other()]),
        correspondentNamesOverride(correspondents),
        documentTagsProvider.overrideWith((ref, id) async* {
          yield await (tags ?? () => fakeTags)();
        }),
      ],
    );
  }

  double height(WidgetTester tester, String title) => tester
      .getSize(
        find.ancestor(of: find.text(title), matching: find.byType(InkWell)),
      )
      .height;

  for (final direction in TextDirection.values) {
    testWidgets('has its lines below each other, ${direction.name}', (
      tester,
    ) async {
      await pump(tester, textDirection: direction);
      final title = tester.getRect(find.text('Electricity bill'));
      final correspondent = tester.getRect(find.text('Northwind Energy'));
      final tag = tester.getRect(find.text('Tax'));
      final date = tester.getRect(find.text('Nov 24, 2026'));
      expect(correspondent.top, greaterThanOrEqualTo(title.bottom));
      expect(tag.top, greaterThanOrEqualTo(correspondent.bottom));
      expect(date.top, lessThan(title.bottom));
      if (direction == TextDirection.ltr) {
        expect(date.left, greaterThan(title.right));
        expect(correspondent.left, title.left);
        expect(date.right, phone.width - 16);
      } else {
        expect(date.right, lessThan(title.left));
        expect(correspondent.right, title.right);
        expect(date.left, 16);
      }
    });
  }

  testWidgets('the title is the most prominent', (tester) async {
    await pump(tester);
    double size(String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;
    for (final text in ['Northwind Energy', 'Tax', 'Nov 24, 2026']) {
      expect(size(text), lessThan(size('Electricity bill')));
    }
  });

  testWidgets('leaves out the lines of what is missing', (tester) async {
    Future<double> heightOf(DocumentSummary document) async {
      await pump(tester, documents: [document]);
      return height(tester, 'Other');
    }

    final none = await heightOf(other());
    final correspondent = await heightOf(other(correspondent: 3));
    expect(find.byType(TagLine), findsNothing);
    final tags = await heightOf(other(tags: [5]));
    final both = await heightOf(other(correspondent: 3, tags: [5]));
    expect(none, greaterThanOrEqualTo(48));
    expect(correspondent, greaterThan(none));
    expect(tags, greaterThan(none));
    expect(both, greaterThan(correspondent));
    expect(both, greaterThan(tags));
  });

  testWidgets('documents do not wait for names, or move when they arrive', (
    tester,
  ) async {
    final correspondents = Completer<Map<int, String>>();
    final tags = Completer<Map<int, DocumentTag>>();
    await pump(
      tester,
      correspondents: () => correspondents.future,
      tags: () => tags.future,
    );
    expect(find.text('Northwind Energy'), findsNothing);
    expect(find.text('3'), findsNothing);
    final before = tester.getTopLeft(find.text('Other'));

    tags.complete(fakeTags);
    await tester.pumpAndSettle();
    expect(find.text('Tax'), findsOneWidget);
    expect(find.text('Northwind Energy'), findsNothing);

    correspondents.complete(fakeCorrespondents);
    await tester.pumpAndSettle();
    expect(find.text('Northwind Energy'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Other')), before);
  });

  testWidgets('tags that fail do not hide the correspondent', (tester) async {
    await pump(tester, tags: () => {5: null, 6: null});
    expect(find.text('Electricity bill'), findsOneWidget);
    expect(find.text('Northwind Energy'), findsOneWidget);
    expect(find.byType(TagLine), findsNothing);
  });

  testWidgets('correspondents that fail do not hide the tags', (tester) async {
    await pump(tester, correspondents: () => {3: null});
    expect(find.text('Electricity bill'), findsOneWidget);
    expect(find.text('Northwind Energy'), findsNothing);
    expect(find.text('Tax'), findsOneWidget);
  });

  testWidgets('what the user may not see leaves no trace', (tester) async {
    await pump(tester, documents: [other()]);
    final none = height(tester, 'Other');
    await pump(
      tester,
      documents: [
        other(correspondent: 44, tags: [55]),
      ],
      correspondents: () => {44: null},
      tags: () => {55: null},
    );
    expect(height(tester, 'Other'), none);
    expect(find.textContaining('44'), findsNothing);
    expect(find.textContaining('55'), findsNothing);
  });

  testWidgets('a row is read out as a whole', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final label = tester.getSemantics(find.text('Electricity bill')).label;
    for (final text in ['Nov 24, 2026', 'Northwind Energy', 'Health', 'Tax']) {
      expect(label, contains(text));
    }
    semantics.dispose();
  });

  testWidgets('no text is cut off by the height of its row, when large', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);
    final row = tester.getRect(
      find.ancestor(
        of: find.text('Electricity bill'),
        matching: find.byType(InkWell),
      ),
    );
    for (final text in ['Electricity bill', 'Northwind Energy', 'Health']) {
      final rect = tester.getRect(find.text(text));
      expect(rect.top, greaterThanOrEqualTo(row.top));
      expect(rect.bottom, lessThanOrEqualTo(row.bottom));
    }
  });
}
