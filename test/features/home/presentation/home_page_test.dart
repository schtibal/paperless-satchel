import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/app_router.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/home/presentation/bottom_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry_page.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/features/login/presentation/add_account_page.dart';
import 'package:paperless_satchel/features/settings/presentation/settings_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_device_auth.dart';
import '../../../support/fake_documents.dart';
import '../../../support/fake_lock.dart';
import '../../../support/fake_pdf_view.dart';
import '../../../support/fake_start.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// The whole app, after a login.
void main() {
  late FakeStart start;
  late GoRouter router;
  late FakeLock lock;

  Future<void> pump(WidgetTester tester, Size size, [StartState? state]) async {
    tester.setWindow(size);
    start = FakeStart(state ?? LoggedIn(fakeAccount('a')));
    lock = FakeLock();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        startNotifierProvider.overrideWith(() => start),
        accountsNotifierProvider.overrideWith(
          () =>
              FakeAccounts([fakeStatus('a'), fakeStatus('b')], selectedId: 'a'),
        ),
        documentsOverride(),
        ...pdfOverrides(),
        lockNotifierProvider.overrideWith(() => lock),
        deviceAuthProvider.overrideWithValue(FakeDeviceAuth()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SatchelApp(),
      ),
    );
    router = container.read(appRouterProvider);
    await tester.pumpAndSettle();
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

  void expectBrowser() {
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(find.byType(DocumentPage, skipOffstage: false), findsNothing);
    expect(find.byType(MenuEntryPage, skipOffstage: false), findsNothing);
  }

  group('on a phone,', () {
    testWidgets('the app starts on the documents, with the menu below', (
      tester,
    ) async {
      await pump(tester, phone);
      expectBrowser();
      expect(find.byType(SidePanel), findsNothing);
      expect(tester.getBottomLeft(find.byType(BottomMenu)).dy, phone.height);
    });

    testWidgets('opening a document slides the menu off the screen', (
      tester,
    ) async {
      await pump(tester, phone);
      final top = tester.getTopLeft(find.byType(BottomMenu)).dy;
      await tester.tap(find.text('Electricity bill'));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        tester.getTopLeft(find.byType(BottomMenu)).dy,
        allOf(greaterThan(top), lessThan(phone.height)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(BottomMenu), findsNothing);
      expect(tester.getSize(find.byType(DocumentPage)), phone);

      await tap(tester, find.byTooltip(_l10n.closeDocument));
      expectBrowser();
      expect(tester.getTopLeft(find.byType(BottomMenu)).dy, top);
    });

    testWidgets('nothing moves if the device asks for that', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pump(tester, phone);
      router.go(AppPaths.document('a', 7));
      await tester.pump();
      await tester.pump();
      expect(find.byType(BottomMenu), findsNothing);
      expect(tester.getTopLeft(find.byType(DocumentPage)), Offset.zero);
      expect(find.byType(DocumentsPage), findsNothing);
    });

    testWidgets('a document that is opened by its address has no menu', (
      tester,
    ) async {
      await pump(tester, phone);
      await go(tester, AppPaths.document('a', 7));
      expect(find.byType(BottomMenu), findsNothing);
      expect(await back(tester), isTrue);
      expectBrowser();
      expect(find.byType(BottomMenu), findsOneWidget);
    });
  });

  testWidgets('a link that opens after a login never shows the menu', (
    tester,
  ) async {
    await pump(tester, phone, const LoginNeeded(null));
    await go(tester, AppPaths.document('a', 7));
    start.become(LoggedIn(fakeAccount('a')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(BottomMenu), findsNothing);
    }
    expect(find.byType(DocumentPage), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('the grid follows when the device turns dark', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await pump(tester, tablet);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    final grid = find.byType(GridView);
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

  group('on a tablet,', () {
    testWidgets('the panel can be hidden and shown', (tester) async {
      await pump(tester, tablet);
      expectBrowser();
      expect(find.byType(BottomMenu), findsNothing);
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
        for (final entry in MenuEntry.values.skip(1)) {
          final label = find.descendant(
            of: find.byType(size == phone ? BottomMenu : SidePanel),
            matching: find.text(entry.label(_l10n)),
          );
          await tester.ensureVisible(label);
          await tester.pumpAndSettle();
          await tap(tester, label);
          expect(
            entry == MenuEntry.settings
                ? find.byType(SettingsPage)
                : find.widgetWithText(MenuEntryPage, _l10n.notAvailableYet),
            findsOneWidget,
          );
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
        await tap(tester, find.byTooltip(_l10n.accounts));
        await tap(tester, find.text(_l10n.addAccount));
        expect(find.byType(AddAccountPage), findsOneWidget);
        expect(find.byType(BottomMenu), findsNothing);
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
        expectBrowser();
        expect(
          tester.widget<DocumentsPage>(find.byType(DocumentsPage)).accountId,
          'b',
        );
        expect(await back(tester), isFalse);
      });

      testWidgets('the account menu closes when the account changes', (
        tester,
      ) async {
        await pump(tester, size);
        await tap(tester, find.byTooltip(_l10n.accounts));
        expect(find.byType(AccountList), findsOneWidget);
        start.become(LoggedIn(fakeAccount('b')));
        await tester.pumpAndSettle();
        expect(find.byType(AccountList, skipOffstage: false), findsNothing);
        expectBrowser();
      });

      testWidgets('addresses that do not exist lead to the documents', (
        tester,
      ) async {
        await pump(tester, size);
        for (final path in [
          'documents',
          'documents/x',
          'documents/7/x',
          'no',
        ]) {
          await go(tester, '/accounts/a/$path');
          expectBrowser();
        }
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
    expect(find.byType(BottomMenu), findsNothing);
    expect(await back(tester), isTrue);
    expectBrowser();
    expect(find.byType(BottomMenu), findsOneWidget);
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
    expect(
      tester
          .getCenter(
            find.descendant(
              of: find.byType(BottomMenu),
              matching: find.text(_l10n.menuSettings),
            ),
          )
          .dx,
      lessThan(phone.width),
    );
  });
}
