import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/dashboard/presentation/dashboard_page.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_overlay.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/features/settings/presentation/settings_page.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/pump_home.dart';
import '../../../support/window_size.dart';
import '../../../support/fake_saved_views.dart';

final _l10n = AppLocalizationsEn();

void main() {
  final menu = find.byType(SidePanel);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tap(tester, find.byTooltip(_l10n.showMenu));
    expect(menu, findsOneWidget);
  }

  Future<void> choose(WidgetTester tester, MenuEntry entry) async {
    final label = find.descendant(
      of: menu,
      matching: find.text(entry.label(_l10n)),
    );
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    await tap(tester, label);
  }

  Future<void> openDocument(WidgetTester tester) async {
    await tap(tester, find.text('Electricity bill'));
    expect(find.byType(DocumentPage), findsOneWidget);
  }

  /// As the system's back action does. Returns whether a page handled it.
  Future<bool> back(WidgetTester tester, Home home) async {
    final handled = await home.router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  for (final width in [320.0, 412.0, 599.0]) {
    testWidgets('a window of $width starts without the menu', (tester) async {
      final size = Size(width, 800);
      await tester.pumpHome(size);
      expect(menu, findsNothing);
      expect(tester.getSize(find.byType(DocumentsPage)), size);
      expect(find.byTooltip(_l10n.showMenu), findsOneWidget);
      expect(find.text(_l10n.menuInbox), findsNothing);
    });
  }

  testWidgets('lies over the content, as wide as in a wide window', (
    tester,
  ) async {
    await tester.pumpHome(phone);
    await openMenu(tester);
    expect(tester.getRect(menu), Rect.fromLTWH(0, 0, 288, phone.height));
    expect(tester.getSize(find.byType(DocumentsPage)), phone);
    for (final entry in MenuEntry.values) {
      expect(
        find.descendant(of: menu, matching: find.text(entry.label(_l10n))),
        findsOneWidget,
      );
    }
  });

  testWidgets('its button closes it', (tester) async {
    await tester.pumpHome(phone);
    await openMenu(tester);
    await tap(tester, find.byTooltip(_l10n.hideMenu));
    expect(menu, findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
  });

  testWidgets('a tap beside it closes it, and does nothing else', (
    tester,
  ) async {
    await tester.pumpHome(phone);
    await openMenu(tester);
    final beside = tester.getCenter(find.text('Electricity bill'));
    await tester.tapAt(Offset(350, beside.dy));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(find.byType(DocumentPage), findsNothing);
  });

  testWidgets('the Escape key closes it', (tester) async {
    await tester.pumpHome(phone);
    await openMenu(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
  });

  testWidgets('every page opens it, and choosing an entry closes it', (
    tester,
  ) async {
    final home = await tester.pumpHome(phone);
    // Saved views has no page of its own. Documents are the last.
    for (final entry in MenuEntry.values.where(_hasPage)) {
      await openMenu(tester);
      await choose(tester, entry);
      expect(menu, findsNothing);
      final page = find.byType(switch (entry) {
        MenuEntry.dashboard => DashboardPage,
        MenuEntry.settings => SettingsPage,
        MenuEntry.correspondents => CorrespondentsPage,
        MenuEntry.tags => TagsPage,
        _ => MenuEntryPage,
      });
      expect(page, findsOneWidget);
      expect(tester.getSize(page), phone);
      expect(find.widgetWithText(AppBar, entry.label(_l10n)), findsOneWidget);
    }
    await openMenu(tester);
    await choose(tester, MenuEntry.documents);
    expect(menu, findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(await back(tester, home), isTrue);
    expect(find.byType(DashboardPage), findsOneWidget);
    expect(await back(tester, home), isFalse);
  });

  testWidgets('says which entry is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpHome(phone);
    await openMenu(tester);
    await choose(tester, MenuEntry.tags);
    await openMenu(tester);
    for (final entry in [MenuEntry.tags, MenuEntry.documents]) {
      expect(
        tester.getSemantics(
          find.descendant(of: menu, matching: find.text(entry.label(_l10n))),
        ),
        isSemantics(isButton: true, isSelected: entry == MenuEntry.tags),
      );
    }
    semantics.dispose();
  });

  testWidgets('screen readers get its name, and not what it covers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpHome(phone);
    expect(find.semantics.byLabel(RegExp('Electricity bill')), findsOneWidget);
    await openMenu(tester);
    expect(find.semantics.byLabel(RegExp('Electricity bill')), findsNothing);
    expect(
      find.semantics.byLabel('Navigation menu').evaluate().single,
      isSemantics(scopesRoute: true, namesRoute: true),
    );
    semantics.dispose();
  });

  testWidgets('the viewer opens it, and back closes it before the document', (
    tester,
  ) async {
    final home = await tester.pumpHome(phone);
    await openDocument(tester);
    expect(tester.getSize(find.byType(DocumentPage)), phone);
    await openMenu(tester);
    expect(await back(tester, home), isTrue);
    expect(menu, findsNothing);
    expect(find.byType(DocumentPage), findsOneWidget);
    expect(await back(tester, home), isTrue);
    expect(find.byType(DocumentPage), findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
    expect(await back(tester, home), isTrue);
    expect(find.byType(DashboardPage), findsOneWidget);
  });

  testWidgets('back closes it on another page before that page', (
    tester,
  ) async {
    final home = await tester.pumpHome(phone);
    await openMenu(tester);
    await choose(tester, MenuEntry.tags);
    await openMenu(tester);
    expect(await back(tester, home), isTrue);
    expect(menu, findsNothing);
    expect(find.byType(TagsPage), findsOneWidget);
    expect(await back(tester, home), isTrue);
    expect(find.byType(TagsPage), findsNothing);
  });

  testWidgets('the system leaves back to the app while it is open', (
    tester,
  ) async {
    final handles = <bool>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
        handles.add(call.arguments as bool);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    // On the dashboard, where back leaves the app.
    final home = await tester.pumpHome(phone, dashboard: true);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await openMenu(tester);
    expect(handles.last, isTrue);
    expect(await back(tester, home), isTrue);
    expect(menu, findsNothing);
    expect(handles.last, isFalse);
    expect(await back(tester, home), isFalse);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('the documents entry closes a document', (tester) async {
    await tester.pumpHome(phone);
    await openDocument(tester);
    await openMenu(tester);
    await choose(tester, MenuEntry.documents);
    expect(menu, findsNothing);
    expect(find.byType(DocumentPage), findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
  });

  testWidgets('back closes info, then the document', (tester) async {
    final home = await tester.pumpHome(phone);
    await openDocument(tester);
    await tap(tester, find.byTooltip(_l10n.documentInfo));
    expect(await back(tester, home), isTrue);
    expect(find.byType(DocumentInfo), findsNothing);
    expect(find.byType(DocumentPage), findsOneWidget);
    expect(await back(tester, home), isTrue);
    expect(find.byType(DocumentPage), findsNothing);
  });

  testWidgets('closes when the account changes', (tester) async {
    final home = await tester.pumpHome(phone);
    await openDocument(tester);
    await openMenu(tester);
    home.start.become(LoggedIn(fakeAccount('b')));
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(
      tester.widget<DashboardPage>(find.byType(DashboardPage)).accountId,
      'b',
    );
  });

  testWidgets('is gone at once when the window becomes wide', (tester) async {
    await tester.pumpHome(phone);
    await openDocument(tester);
    final state = tester.state(find.byType(DocumentPage));
    await openMenu(tester);

    tester.setWindow(uprightTablet);
    await tester.pump();
    await tester.pump();
    expect(menu, findsNothing);
    expect(find.byTooltip(_l10n.showMenu).hitTestable(), findsOneWidget);
    expect(tester.state(find.byType(DocumentPage)), state);

    tester.setWindow(phone);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(tester.state(find.byType(DocumentPage)), state);
  });

  testWidgets('leaves nothing over the panel of a wide window', (tester) async {
    await tester.pumpHome(phone);
    await openMenu(tester);
    tester.setWindow(tablet);
    await tester.pumpAndSettle();
    expect(menu, findsOneWidget);
    expect(tester.getTopLeft(find.byType(DocumentsPage)).dx, 288);
    expect(find.text('Electricity bill').hitTestable(), findsOneWidget);
  });

  testWidgets('the window can become wide while the menu closes', (
    tester,
  ) async {
    await tester.pumpHome(phone);
    await openMenu(tester);
    await tester.tap(find.byTooltip(_l10n.hideMenu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(menu, findsOneWidget);
    tester.setWindow(uprightTablet);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(find.byType(DocumentsPage), findsOneWidget);
  });

  testWidgets('does not change whether a wide window has the panel', (
    tester,
  ) async {
    await tester.pumpHome(tablet);
    await tap(tester, find.byTooltip(_l10n.hideMenu));
    tester.setWindow(phone);
    await tester.pumpAndSettle();
    await openMenu(tester);
    tester.setWindow(tablet);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);

    await tap(tester, find.byTooltip(_l10n.showMenu));
    tester.setWindow(phone);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    await openMenu(tester);
    await tap(tester, find.byTooltip(_l10n.hideMenu));
    tester.setWindow(tablet);
    await tester.pumpAndSettle();
    expect(menu, findsOneWidget);
  });

  testWidgets('slides in', (tester) async {
    await tester.pumpHome(phone);
    await tester.tap(find.byTooltip(_l10n.showMenu));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopLeft(menu).dx, allOf(greaterThan(-288), lessThan(0)));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(menu).dx, 0);
  });

  testWidgets('nothing moves if the device asks for that', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final home = await tester.pumpHome(phone);
    await tester.tap(find.byTooltip(_l10n.showMenu));
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(menu).dx, 0);
    await tester.tap(find.byTooltip(_l10n.hideMenu));
    await tester.pump();
    await tester.pump();
    expect(menu, findsNothing);
    home.router.go(AppPaths.document('a', 7));
    await tester.pump();
    await tester.pump();
    expect(tester.getTopLeft(find.byType(DocumentPage)), Offset.zero);
    expect(find.byType(DocumentsPage), findsNothing);
  });

  testWidgets('is on the right in languages from right to left', (
    tester,
  ) async {
    tester.setWindow(phone);
    await tester.pumpApp(
      _opener(),
      textDirection: TextDirection.rtl,
      overrides: _accounts(),
    );
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(tester.getTopRight(menu).dx, greaterThan(phone.width));
    await tester.pumpAndSettle();
    expect(tester.getTopRight(menu).dx, phone.width);
  });

  testLayouts(
    _opener,
    overrides: _accounts,
    open: (tester) async {
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget);
      expect(
        find.descendant(
          of: menu,
          matching: find.byIcon(Icons.account_circle_outlined),
        ),
        findsOneWidget,
      );
    },
    content: {
      'Open',
      for (final view in fakeSavedViews) view.name,
      ...{'1,204', '12', '3'},
    },
  );
}

List<Override> _accounts() => [
  ...savedViewsOverrides(),
  accountsNotifierProvider.overrideWith(
    () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
  ),
];

Widget _opener() => Scaffold(
  body: Builder(
    builder: (context) => TextButton(
      onPressed: () => unawaited(
        showMenuOverlay(
          context,
          accountId: 'a',
          selected: MenuEntry.documents,
          onSelect: (_) {},
          onSelectView: (_) {},
        ),
      ),
      child: const Text('Open'),
    ),
  ),
);

bool _hasPage(MenuEntry entry) =>
    entry != MenuEntry.savedViews && entry != MenuEntry.documents;
