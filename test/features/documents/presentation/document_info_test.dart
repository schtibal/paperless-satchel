import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_documents.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

/// The details of a document.
void main() {
  final bill = fakeDocuments.first.copyWith(documentTypeId: 4);

  List<Override> overrides({Map<int, String?> types = const {4: 'Invoice'}}) =>
      [
        ...namesOverrides(),
        documentTypeNameProvider.overrideWith(
          (ref, key) async => types[key.documentTypeId],
        ),
      ];

  Widget info(DocumentSummary document) => Scaffold(
    body: DocumentInfo(accountId: 'a', document: document),
  );

  testWidgets('has title, date, correspondent, type and tags', (tester) async {
    await tester.pumpApp(info(bill), overrides: overrides());

    for (final text in [
      _l10n.documentTitleLabel,
      'Electricity bill',
      _l10n.documentCreatedLabel,
      'Nov 24, 2026',
      _l10n.documentCorrespondentLabel,
      'Northwind Energy',
      _l10n.documentTypeLabel,
      'Invoice',
      _l10n.documentTagsLabel,
      'Health',
      'Tax',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // By name, each on a line of its own.
    expect(
      tester.getTopLeft(find.text('Health')).dy,
      lessThan(tester.getTopLeft(find.text('Tax')).dy),
    );
  });

  testWidgets('leaves out what the document does not have', (tester) async {
    await tester.pumpApp(info(fakeDocuments.last), overrides: overrides());

    expect(find.text(_l10n.documentCorrespondentLabel), findsNothing);
    expect(find.text(_l10n.documentTypeLabel), findsNothing);
    expect(find.text(_l10n.documentTagsLabel), findsNothing);
  });

  testWidgets('leaves out what the user may not see', (tester) async {
    await tester.pumpApp(info(bill), overrides: overrides(types: {}));

    expect(find.text(_l10n.documentTypeLabel), findsNothing);
  });

  testWidgets('reads each label with its value', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpApp(info(bill), overrides: overrides());

    expect(
      find.bySemanticsLabel('${_l10n.documentTypeLabel}\nInvoice'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testLayouts(
    () => info(bill),
    overrides: overrides,
    content: {
      'Electricity bill',
      'Nov 24, 2026',
      'Northwind Energy',
      'Invoice',
      'Health',
      'Tax',
    },
  );
}
