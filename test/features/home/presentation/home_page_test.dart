import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry_page.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/features/login/presentation/add_account_page.dart';
import 'package:paperless_satchel/features/settings/presentation/settings_page.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_lock.dart';
import '../../../support/fake_start.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// The whole app, after a login.
void main() {
  late FakeStart start;
  late GoRouter router;
  late FakeLock lock;

  Future<void> pump(WidgetTester tester, Size size) async {
    (:start, :lock, :router) = await tester.pumpHome(size);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openDocument(WidgetTester tester) async {
    await tap(tester, find.text('Electricity bill'));
    expect(find.byType(DocumentPage), findsOneWidget);
  }

  /// As the back button does. Returns whether a page handled it.
  Future<bool> back(WidgetTester tester) async {
    final handled = await router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  Future<void> go(WidgetTester tester, String path) async {
    router.go(path);
    await tester.pumpAndSettle();
  }

  void expectDashboard(WidgetTester tester, [String account = 'a']) {
    expect(
      tester.widget<DashboardPage>(find.byType(DashboardPage)).accountId,
      account,
    );
  }

  void expectBrowser() {
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(find.byType(DocumentPage, skipOffstage: false), findsNothing);
    expect(find.byType(MenuEntryPage, skipOffstage: false), findsNothing);
  }

  testWidgets('the grid follows when the device turns dark', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await pump(tester, tablet);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    final grid = find.byType(SliverGrid);
    final boxes = tester.widgetList<ColoredBox>(
      find.descendant(of: grid, matching: find.byType(ColoredBox)),
    );
    final colors = Theme.of(tester.element(grid)).colorScheme;
    expect(colors.brightness, Brightness.dark);
    expect([
      for (final box in boxes) box.color,
    ], contains(colors.surfaceContainerHigh));
    expect([
      for (final box in boxes) box.color.computeLuminance(),
    ], everyElement(lessThan(0.5)));
  });

  testWidgets('the info sheet covers the panel too', (tester) async {
    await pump(tester, uprightTablet);
    await tap(tester, find.byTooltip(_l10n.showMenu));
    await openDocument(tester);
    await tap(tester, find.byTooltip(_l10n.documentInfo));
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.getSize(find.byType(ModalBarrier).last), uprightTablet);
  });

  for (final size in [phone, tablet]) {
    testWidgets('a document opens from every view at $size', (tester) async {
      await pump(tester, size);
      for (final name in [
        _l10n.documentsViewList,
        _l10n.documentsViewCompact,
        _l10n.documentsViewThumbnails,
      ]) {
        await tap(tester, find.byType(PopupMenuButton<DocumentsView>));
        await tap(tester, find.text(name));
        await openDocument(tester);
        await tap(tester, find.byTooltip(_l10n.closeDocument));
        expectBrowser();
        expect(find.byTooltip(_l10n.documentsViewButton(name)), findsOneWidget);
      }
    });

    testWidgets('back closes the choice of views only, at $size', (
      tester,
    ) async {
      await pump(tester, size);
      await tap(tester, find.byType(PopupMenuButton<DocumentsView>));
      expect(find.text(_l10n.documentsViewList), findsOneWidget);
      expect(await back(tester), isTrue);
      expect(find.text(_l10n.documentsViewList), findsNothing);
      expectBrowser();
    });

    testWidgets('another account closes the choice of views, at $size', (
      tester,
    ) async {
      await pump(tester, size);
      await tap(tester, find.byType(PopupMenuButton<DocumentsView>));
      start.become(LoggedIn(fakeAccount('b')));
      await tester.pumpAndSettle();
      expect(find.text(_l10n.documentsViewList), findsNothing);
      expectDashboard(tester, 'b');
    });
  }

  group('on a tablet,', () {
    testWidgets('the panel can be hidden and shown', (tester) async {
      await pump(tester, tablet);
      expectBrowser();
      expect(tester.getTopLeft(find.byType(DocumentsPage)).dx, 288);

      await tap(tester, find.byTooltip(_l10n.hideMenu));
      expect(find.byType(SidePanel), findsNothing);
      expect(tester.getTopLeft(find.byType(DocumentsPage)).dx, 0);

      await tap(tester, find.byTooltip(_l10n.showMenu));
      expect(tester.getTopLeft(find.byType(DocumentsPage)).dx, 288);
    });

    testWidgets('a document replaces the browser, beside the panel', (
      tester,
    ) async {
      await pump(tester, tablet);
      await openDocument(tester);
      expect(find.byType(DocumentsPage), findsNothing);
      expect(find.byType(SidePanel), findsOneWidget);
      expect(tester.getTopLeft(find.byType(DocumentPage)).dx, 288);

      await tap(tester, find.byTooltip(_l10n.closeDocument));
      expectBrowser();
      expect(find.byType(SidePanel), findsOneWidget);
    });

    testWidgets('the panel stays hidden, and comes back, with a document', (
      tester,
    ) async {
      await pump(tester, tablet);
      await tap(tester, find.byTooltip(_l10n.hideMenu));
      await openDocument(tester);
      expect(find.byType(SidePanel), findsNothing);
      await tap(tester, find.byTooltip(_l10n.showMenu));
      expect(find.byType(SidePanel), findsOneWidget);
      expect(find.byType(DocumentPage), findsOneWidget);
    });

    testWidgets('the documents entry closes a document', (tester) async {
      await pump(tester, tablet);
      await openDocument(tester);
      await tap(
        tester,
        find.descendant(
          of: find.byType(SidePanel),
          matching: find.text(_l10n.menuDocuments),
        ),
      );
      expectBrowser();
    });

    testWidgets('the documents entry refreshes the browser quietly', (
      tester,
    ) async {
      await pump(tester, tablet);
      final notifier =
          ProviderScope.containerOf(tester.element(find.byType(DocumentsPage)))
                  .read(
                    documentsNotifierProvider(const DocumentsQuery('a'))
                        .notifier,
                  )
              as FakeDocuments;
      await tap(
        tester,
        find.descendant(
          of: find.byType(SidePanel),
          matching: find.text(_l10n.menuDocuments),
        ),
      );

      expect(notifier.refreshes, [true]);
    });

    testWidgets('back closes info, then the document', (tester) async {
      await pump(tester, tablet);
      await openDocument(tester);
      await tap(tester, find.byTooltip(_l10n.documentInfo));
      expect(find.byType(DocumentInfo), findsOneWidget);
      expect(await back(tester), isTrue);
      expect(find.byType(DocumentInfo), findsNothing);
      expect(find.byType(DocumentPage), findsOneWidget);
      expect(await back(tester), isTrue);
      expectBrowser();
      expect(await back(tester), isTrue);
      expectDashboard(tester);
      expect(await back(tester), isFalse);
    });

    testWidgets('close works while info is shown', (tester) async {
      await pump(tester, tablet);
      await openDocument(tester);
      await tap(tester, find.byTooltip(_l10n.documentInfo));
      await tap(tester, find.byTooltip(_l10n.closeDocument));
      expectBrowser();
    });
  });

  for (final size in [phone, tablet]) {
    group('at $size,', () {
      testWidgets('the menu leads to each page, and back to documents', (
        tester,
      ) async {
        await pump(tester, size);
        // Saved views has no page of its own.
        for (final entry in MenuEntry.values.where(
          (entry) => !const {
            MenuEntry.dashboard,
            MenuEntry.documents,
            MenuEntry.savedViews,
          }.contains(entry),
        )) {
          if (size == phone) await tap(tester, find.byTooltip(_l10n.showMenu));
          final label = find.descendant(
            of: find.byType(SidePanel),
            matching: find.text(entry.label(_l10n)),
          );
          await tester.ensureVisible(label);
          await tester.pumpAndSettle();
          await tap(tester, label);
          expect(switch (entry) {
            MenuEntry.settings => find.byType(SettingsPage),
            MenuEntry.correspondents => find.byType(CorrespondentsPage),
            MenuEntry.tags => find.byType(TagsPage),
            _ => find.widgetWithText(MenuEntryPage, _l10n.notAvailableYet),
          }, findsOneWidget);
          expect(
            find.widgetWithText(AppBar, entry.label(_l10n)),
            findsOneWidget,
          );
        }
        expect(await back(tester), isTrue);
        expectBrowser();
      });

      testWidgets('an account can be added over everything', (tester) async {
        await pump(tester, size);
        if (size == phone) await tap(tester, find.byTooltip(_l10n.showMenu));
        await tap(tester, find.byTooltip(_l10n.accounts));
        await tap(tester, find.text(_l10n.addAccount));
        expect(find.byType(AddAccountPage), findsOneWidget);
        expect(find.byType(SidePanel), findsNothing);
        expect(tester.getSize(find.byType(AddAccountPage)), size);
        expect(await back(tester), isTrue);
        expectBrowser();
      });

      testWidgets('nothing of one account is left for another', (tester) async {
        await pump(tester, size);
        await openDocument(tester);
        await tap(tester, find.byTooltip(_l10n.documentInfo));
        expect(find.byType(DocumentInfo), findsOneWidget);
        start.become(LoggedIn(fakeAccount('b')));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentInfo, skipOffstage: false), findsNothing);
        expectDashboard(tester, 'b');
        expect(await back(tester), isFalse);
      });

      testWidgets('the account menu closes when the account changes', (
        tester,
      ) async {
        await pump(tester, size);
        if (size == phone) await tap(tester, find.byTooltip(_l10n.showMenu));
        await tap(tester, find.byTooltip(_l10n.accounts));
        expect(find.byType(AccountList), findsOneWidget);
        start.become(LoggedIn(fakeAccount('b')));
        await tester.pumpAndSettle();
        expect(find.byType(AccountList, skipOffstage: false), findsNothing);
        expectDashboard(tester, 'b');
      });

      testWidgets('addresses that do not exist lead to the dashboard, or '
          'to the list that they are in', (tester) async {
        await pump(tester, size);
        for (final path in ['documents', 'documents/7/x', 'no']) {
          await go(tester, '/accounts/a/$path');
          expectDashboard(tester);
        }
        await go(tester, '/accounts/a/documents/x');
        expectBrowser();
      });
    });
  }

  testWidgets('a document stays open when the layout changes', (tester) async {
    await pump(tester, phone);
    await openDocument(tester);
    final state = tester.state(find.byType(DocumentPage));
    tester.setWindow(tablet);
    await tester.pumpAndSettle();
    expect(find.byType(SidePanel), findsOneWidget);
    expect(tester.state(find.byType(DocumentPage)), state);
    await tap(tester, find.byTooltip(_l10n.documentInfo));
    tester.setWindow(phone);
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(DocumentPage)), state);
    expect(find.byType(DocumentInfo), findsNothing);
    expect(find.byType(SidePanel), findsNothing);
    expect(await back(tester), isTrue);
    expectBrowser();
  });

  testWidgets('back does not change the pages below the lock', (tester) async {
    await pump(tester, phone);
    await openDocument(tester);
    lock
      ..result = AuthResult.failed
      ..become(const AppLockState(period: LockPeriod.onActivate, locked: true));
    await tester.pumpAndSettle();
    expect(find.byType(DocumentPage), findsNothing);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    lock.become(const AppLockState(period: LockPeriod.onActivate));
    await tester.pumpAndSettle();
    expect(find.byType(DocumentPage), findsOneWidget);
  });

  testWidgets('a page of the menu stays open when the layout changes', (
    tester,
  ) async {
    await pump(tester, tablet);
    await tap(tester, find.text(_l10n.menuSettings));
    tester.setWindow(phone);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.byType(SidePanel), findsNothing);
  });
}
