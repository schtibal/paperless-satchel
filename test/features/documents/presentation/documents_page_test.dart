import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/document_rows.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/paper.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  const page = DocumentsPage(accountId: 'a');
  final accounts = accountsNotifierProvider.overrideWith(
    () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
  );

  Future<void> pump(
    WidgetTester tester, {
    Size size = phone,
    FutureOr<List<DocumentSummary>> Function()? documents,
    bool settle = true,
  }) {
    tester.setWindow(size);
    return tester.pumpApp(
      page,
      overrides: [
        accounts,
        documentsOverride(documents),
        ...namesOverrides(),
        viewsOverride(),
      ],
      settle: settle,
    );
  }

  testWidgets('shows title and date, and the account menu', (tester) async {
    await pump(tester);
    expect(find.text(_l10n.menuDocuments), findsOneWidget);
    expect(find.text('Electricity bill'), findsOneWidget);
    expect(find.text('Nov 24, 2026'), findsOneWidget);
    expect(find.byType(AccountMenuButton), findsOneWidget);
  });

  testWidgets('is a list in a narrow window', (tester) async {
    await pump(tester);
    expect(find.byType(SliverGrid), findsNothing);
    expect(find.byType(DocumentRows), findsOneWidget);
  });

  testWidgets('is a grid in a wide window', (tester) async {
    await pump(tester, size: tablet);
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.byType(DocumentRows), findsNothing);
  });

  testWidgets('says that it loads', (tester) async {
    await pump(
      tester,
      documents: () => Completer<List<DocumentSummary>>().future,
      settle: false,
    );
    expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
  });

  testWidgets('says that there are no documents', (tester) async {
    await pump(tester, documents: () => []);
    expect(find.text(_l10n.noDocuments), findsOneWidget);
  });

  for (final (Exception error, text) in [
    (const NoConnectionException(), _l10n.documentsErrorConnection),
    (const RequestTimeoutException(), _l10n.documentsErrorConnection),
    (const ServerErrorException(), _l10n.documentsErrorOther),
    (Exception('private'), _l10n.documentsErrorOther),
  ]) {
    testWidgets('can try again after ${error.runtimeType}', (tester) async {
      var fails = true;
      await pump(tester, documents: () => fails ? throw error : fakeDocuments);
      expect(find.text(text), findsOneWidget);
      fails = false;
      await tester.tap(find.text(_l10n.retry));
      await tester.pumpAndSettle();
      expect(find.text('Electricity bill'), findsOneWidget);
    });
  }

  testLayouts(
    () => page,
    overrides: () => [
      accounts,
      documentsOverride(),
      ...namesOverrides(),
      viewsOverride(),
    ],
    content: fakeDocumentText,
  );

  group('of a correspondent,', () {
    testLayouts(
      () => const DocumentsPage(accountId: 'a', correspondentId: 3),
      overrides: () => [
        accounts,
        documentsOverride(),
        ...namesOverrides(),
        viewsOverride(),
      ],
      content: fakeDocumentText,
    );
  });

  group('with an error,', () {
    testLayouts(
      () => page,
      overrides: () => [
        accounts,
        documentsOverride(() => throw const NoConnectionException()),
        ...namesOverrides(),
        viewsOverride(),
      ],
    );
  });

  for (final size in [phone, tablet]) {
    testWidgets('the last document clears the system bar at $size', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(bottom: 48);
      await pump(
        tester,
        size: size,
        documents: () => [for (var i = 0; i < 40; i++) ...fakeDocuments],
      );
      final scrollable = find.byType(CustomScrollView);
      await tester.drag(scrollable, const Offset(0, -20000));
      await tester.pumpAndSettle();
      expect(
        tester.getBottomLeft(find.text('Oct 5, 2026').last).dy,
        lessThanOrEqualTo(size.height - 48),
      );
    });
  }

  testWidgets('a grid has room for large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: uprightTablet);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(Paper).first).height, greaterThan(100));
  });
}
