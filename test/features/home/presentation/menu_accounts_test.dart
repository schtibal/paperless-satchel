import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// The accounts icon in the header of the menu, in the whole app.
void main() {
  final menu = find.byType(SidePanel);
  final list = find.byType(AccountList);
  final icon = find.descendant(
    of: menu,
    matching: find.byTooltip(_l10n.accounts),
  );

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<bool> back(WidgetTester tester, Home home) async {
    final handled = await home.router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  FakeAccounts accounts(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(DocumentsPage, skipOffstage: false)),
  ).read(accountsNotifierProvider.notifier) as FakeAccounts;

  // A phone, an upright tablet where the user showed the panel, and a tablet.
  for (final (name, size, narrow) in [
    ('a phone', phone, true),
    ('an upright tablet', uprightTablet, false),
    ('a tablet', tablet, false),
  ]) {
    group('on $name,', () {
      Future<Home> pump(WidgetTester tester) async {
        final home = await tester.pumpHome(size);
        if (size == uprightTablet) {
          await tap(tester, find.byTooltip(_l10n.showMenu));
        }
        return home;
      }

      Future<void> openMenu(WidgetTester tester) async {
        if (narrow) await tap(tester, find.byTooltip(_l10n.showMenu));
        expect(icon, findsOneWidget);
      }

      testWidgets('the browser has no accounts icon of its own', (
        tester,
      ) async {
        await pump(tester);
        expect(
          find.descendant(
            of: find.byType(DocumentsPage),
            matching: find.byTooltip(_l10n.accounts),
          ),
          findsNothing,
        );
        expect(
          find.byTooltip(_l10n.accounts),
          narrow ? findsNothing : findsOneWidget,
        );
      });

      testWidgets('every page reaches the accounts', (tester) async {
        final home = await pump(tester);
        for (final entry in MenuEntry.values) {
          home.router.go(AppPaths.menuEntry('a', entry.path));
          await tester.pumpAndSettle();
          await openMenu(tester);
          if (narrow) await tap(tester, find.byTooltip(_l10n.hideMenu));
        }
        home.router.go(AppPaths.document('a', 7));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentPage), findsOneWidget);
        await openMenu(tester);
      });

      testWidgets('the icon opens the list, ${narrow ? 'closing' : 'keeping'} '
          'the menu', (tester) async {
        await pump(tester);
        await openMenu(tester);
        await tap(tester, icon);
        expect(list, findsOneWidget);
        expect(menu, narrow ? findsNothing : findsOneWidget);
        expect(find.text('user-b'), findsOneWidget);
      });

      testWidgets('back closes the list, and only that', (tester) async {
        final home = await pump(tester);
        await openMenu(tester);
        await tap(tester, icon);
        expect(await back(tester, home), isTrue);
        expect(list, findsNothing);
        expect(menu, narrow ? findsNothing : findsOneWidget);
        expect(find.byType(DocumentsPage), findsOneWidget);
        // The browser leads to the dashboard.
        expect(await back(tester, home), isTrue);
        expect(find.byType(DashboardPage), findsOneWidget);
      });

      testWidgets('another account can be chosen', (tester) async {
        final home = await pump(tester);
        await openMenu(tester);
        await tap(tester, icon);
        await tap(tester, find.text('user-b'));
        expect(accounts(tester).calls, ['select b']);
        expect(list, findsNothing);
        home.start.become(LoggedIn(fakeAccount('b')));
        await tester.pumpAndSettle();
        expect(
          tester.widget<DashboardPage>(find.byType(DashboardPage)).accountId,
          'b',
        );
        expect(menu, narrow ? findsNothing : findsOneWidget);
      });
    });
  }
}
