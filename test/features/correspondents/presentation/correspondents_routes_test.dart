import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/filter_line.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_correspondents.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// From the menu to the documents of a correspondent, and back.
void main() {
  final many = [
    for (var id = 1; id <= 200; id++)
      Correspondent(id: id, name: 'Name ${1000 + id}', documentCount: 1),
  ];

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openPage(WidgetTester tester, Size size) async {
    if (size == phone) await tap(tester, find.byTooltip(_l10n.showMenu));
    await tap(tester, find.text(_l10n.menuCorrespondents));
  }

  Future<void> showDocuments(WidgetTester tester, String name) =>
      tap(tester, find.byTooltip(_l10n.correspondentDocuments(name)));

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  for (final size in [phone, tablet]) {
    testWidgets('the menu leads to the list at $size', (tester) async {
      await tester.pumpHome(size);
      await openPage(tester, size);
      expect(find.byType(CorrespondentsPage), findsOneWidget);
      expect(find.text(_l10n.notAvailableYet), findsNothing);
      expect(
        tester.widget<HomePage>(find.byType(HomePage)).selected,
        MenuEntry.correspondents,
      );
      await back(tester);
      expect(find.byType(CorrespondentsPage), findsNothing);
      expect(find.byType(DocumentsPage), findsOneWidget);
    });

    testWidgets('the icon leads to its documents at $size', (tester) async {
      final home = await tester.pumpHome(size);
      await openPage(tester, size);
      await showDocuments(tester, 'Northwind Energy');

      final page = tester.widget<DocumentsPage>(find.byType(DocumentsPage));
      expect(page.accountId, 'a');
      expect(page.correspondentId, 3);
      expect(
        find.descendant(
          of: find.byType(FilterLine),
          matching: find.text(
            _l10n.filteredByCorrespondent('Northwind Energy'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(DocumentsPage),
          matching: find.byType(AccountMenuButton),
        ),
        findsNothing,
      );
      expect(
        home.router.routerDelegate.currentConfiguration.uri.path,
        '/accounts/a/correspondents/3',
      );
      expect(
        tester.widget<HomePage>(find.byType(HomePage)).selected,
        MenuEntry.correspondents,
      );
      expect(
        find.byTooltip(_l10n.showMenu),
        size == phone ? findsOneWidget : findsNothing,
      );
    });

    for (final button in [true, false]) {
      testWidgets('back keeps the place, filter and order at $size, '
          '${button ? 'button' : 'system'}', (tester) async {
        final fake = FakeCorrespondents(all: many);
        await tester.pumpHome(size, correspondents: fake);
        await openPage(tester, size);
        await tap(tester, find.byTooltip(_l10n.sort));
        await tap(tester, find.text(_l10n.sortDescending));
        await tap(tester, find.byTooltip(_l10n.filter));
        await tester.enterText(
          find.widgetWithText(TextField, _l10n.filterName),
          'name 11',
        );
        await tap(tester, find.text(_l10n.filterApply));
        await tester.drag(find.byType(ListView).last, const Offset(0, -1500));
        await tester.pumpAndSettle();

        final name = many
            .map((item) => item.name)
            .firstWhere(
              (name) =>
                  find.text(name).evaluate().isNotEmpty &&
                  tester.getRect(find.text(name)).top > 200 &&
                  tester.getRect(find.text(name)).bottom < 400,
            );
        final before = tester.getTopLeft(find.text(name));
        await showDocuments(tester, name);
        expect(find.byType(CorrespondentsPage), findsNothing);
        if (button) {
          await tap(tester, find.byTooltip('Back'));
        } else {
          await back(tester);
        }
        expect(find.byType(CorrespondentsPage), findsOneWidget);
        expect(tester.getTopLeft(find.text(name)), before);
        expect(find.byTooltip(_l10n.filterActive), findsOneWidget);
        expect(fake.firstCounts, hasLength(1));
      });
    }

    testWidgets('what arrives while documents are shown does not move it at '
        '$size', (tester) async {
      final fake = FakeCorrespondents(all: many.sublist(50));
      await tester.pumpHome(size, correspondents: fake);
      await openPage(tester, size);
      await tester.drag(find.byType(ListView).last, const Offset(0, -2560));
      await tester.pumpAndSettle();
      final name = many
          .map((item) => item.name)
          .firstWhere(
            (name) =>
                find.text(name).evaluate().isNotEmpty &&
                tester.getRect(find.text(name)).top > 200,
          );
      final before = tester.getTopLeft(find.text(name));
      await showDocuments(tester, name);
      fake.become(many);
      await tester.pumpAndSettle();
      await back(tester);
      expect(tester.getTopLeft(find.text(name)), before);
    });

    testWidgets('removing the filter leads to all documents at $size', (
      tester,
    ) async {
      final home = await tester.pumpHome(size);
      await openPage(tester, size);
      await showDocuments(tester, 'Northwind Energy');
      await tap(tester, find.byTooltip(_l10n.removeFilter));
      expect(
        home.router.routerDelegate.currentConfiguration.uri.path,
        '/accounts/a',
      );
      expect(find.byType(FilterLine), findsNothing);
    });

    testWidgets('a document closes to the documents at $size', (tester) async {
      final home = await tester.pumpHome(size);
      await openPage(tester, size);
      await showDocuments(tester, 'Northwind Energy');
      for (final close in [
        () => tap(tester, find.byTooltip(_l10n.closeDocument)),
        () => back(tester),
      ]) {
        await tap(tester, find.text('Electricity bill'));
        expect(
          tester
              .widget<DocumentPage>(find.byType(DocumentPage))
              .address!
              .query
              .correspondentId,
          3,
        );
        expect(
          home.router.routerDelegate.currentConfiguration.uri.path,
          '/accounts/a/correspondents/3/documents/7',
        );
        await close();
        expect(find.byType(DocumentPage), findsNothing);
        expect(
          tester
              .widget<DocumentsPage>(find.byType(DocumentsPage))
              .correspondentId,
          3,
        );
      }
    });
  }

  testWidgets('an address that is not one leads to the list', (tester) async {
    final home = await tester.pumpHome(tablet);
    home.router.go('/accounts/a/correspondents/x');
    await tester.pumpAndSettle();
    expect(find.byType(CorrespondentsPage), findsOneWidget);
    home.router.go('/accounts/a/correspondents/3/documents/x');
    await tester.pumpAndSettle();
    expect(
      tester.widget<DocumentsPage>(find.byType(DocumentsPage)).correspondentId,
      3,
    );
  });

  testWidgets('another account starts at its dashboard', (tester) async {
    final home = await tester.pumpHome(tablet);
    await openPage(tester, tablet);
    home.start.become(LoggedIn(fakeAccount('b')));
    await tester.pumpAndSettle();
    expect(find.byType(CorrespondentsPage), findsNothing);
    expect(
      tester.widget<DashboardPage>(find.byType(DashboardPage)).accountId,
      'b',
    );
  });

  for (final open in [_l10n.filter, _l10n.sort]) {
    testWidgets('another account closes "$open"', (tester) async {
      final home = await tester.pumpHome(phone);
      await openPage(tester, phone);
      await tap(tester, find.byTooltip(open));
      home.start.become(LoggedIn(fakeAccount('b')));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text(_l10n.sortAscending), findsNothing);
      expect(find.byType(DashboardPage), findsOneWidget);
    });
  }
}
