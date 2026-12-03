import 'package:flutter/rendering.dart';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_saved_views.dart';
import '../../../support/fake_start.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

final _accountsIcon = find.byIcon(Icons.account_circle_outlined);
final _hideIcon = find.byIcon(Icons.menu_open);

void main() {
  late List<MenuEntry> selected;
  late int hidden;

  Widget page({VoidCallback? onAccounts}) => Scaffold(
    body: SidePanel(
      accountId: 'a',
      selected: MenuEntry.documents,
      onSelect: selected.add,
      onSelectView: (_) {},
      onHide: () => hidden++,
      onAccounts: onAccounts,
    ),
  );

  List<Override> overrides() => [
    ...savedViewsOverrides(),
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a'), fakeStatus('b')], selectedId: 'a'),
    ),
    keepFilesAvailableProvider.overrideWith((ref) => false),
    startNotifierProvider.overrideWith(
      () => FakeStart(LoggedIn(fakeAccount('a'))),
    ),
  ];

  Future<void> pump(
    WidgetTester tester, {
    VoidCallback? onAccounts,
    TextDirection textDirection = TextDirection.ltr,
  }) => tester.pumpApp(
    page(onAccounts: onAccounts),
    overrides: overrides(),
    textDirection: textDirection,
  );

  setUp(() {
    selected = [];
    hidden = 0;
  });

  testWidgets('says when it is to be hidden', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(_l10n.hideMenu));
    expect(hidden, 1);
  });

  testWidgets('has every entry, and selects those with a page', (tester) async {
    await pump(tester);
    for (final entry in MenuEntry.values) {
      await tester.ensureVisible(find.text(entry.label(_l10n)));
      await tester.pump();
      await tester.tap(find.text(entry.label(_l10n)));
      await tester.pump();
    }
    expect(selected, [
      for (final entry in MenuEntry.values)
        if (entry != MenuEntry.savedViews) entry,
    ]);
  });

  testWidgets('says which entry is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(
      tester.getSemantics(find.text(_l10n.menuDocuments)),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  for (final direction in TextDirection.values) {
    testWidgets(
      'has the accounts at the end of its header, ${direction.name}',
      (tester) async {
        await pump(tester, textDirection: direction);
        final panel = tester.getRect(find.byType(SidePanel));
        final accounts = tester.getRect(_accountsIcon);
        final hide = tester.getRect(_hideIcon);
        final title = tester.getRect(find.text(_l10n.appTitle));
        final first = tester.getRect(find.text(_l10n.menuDocuments));
        final ltr = direction == TextDirection.ltr;

        expect(find.byTooltip(_l10n.accounts), findsOneWidget);
        expect(accounts.center.dy, closeTo(hide.center.dy, 1));
        expect(accounts.bottom, lessThan(first.top));
        if (ltr) {
          expect(hide.right, lessThan(title.left));
          expect(title.right, lessThanOrEqualTo(accounts.left));
          expect(panel.right - accounts.right, lessThan(40));
        } else {
          expect(hide.left, greaterThan(title.right));
          expect(title.left, greaterThanOrEqualTo(accounts.right));
          expect(accounts.left - panel.left, lessThan(40));
        }
      },
    );
  }

  testWidgets('opens the list of accounts, and stays', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip(_l10n.accounts));
    await tester.pumpAndSettle();
    expect(find.byType(AccountList), findsOneWidget);
    expect(find.byType(SidePanel), findsOneWidget);
    expect(hidden, 0);
  });

  testWidgets('leaves the list to its owner where asked', (tester) async {
    var accounts = 0;
    await pump(tester, onAccounts: () => accounts++);
    await tester.tap(find.byTooltip(_l10n.accounts));
    await tester.pumpAndSettle();
    expect(accounts, 1);
    expect(find.byType(AccountList), findsNothing);
  });

  testWidgets('is read as hide, name, accounts, then the entries', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final wanted = [
      _l10n.hideMenu,
      _l10n.appTitle,
      _l10n.accounts,
      _l10n.menuDocuments,
      _l10n.menuInbox,
    ];
    expect([
      for (final text in _readingOrder(tester))
        if (wanted.contains(text)) text,
    ], wanted);
    semantics.dispose();
  });

  testWidgets(
    'keeps the accounts in reach with large text in a long language',
    (tester) async {
      tester.setWindow(const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpApp(
        page(),
        overrides: overrides(),
        locale: pseudoLocale,
      );
      final panel = tester.getRect(find.byType(SidePanel));
      final accounts = tester.getRect(_accountsIcon);
      expect(panel.right - accounts.right, lessThan(40));
      expect(accounts.top, greaterThanOrEqualTo(0));
      expect(tester.getRect(_hideIcon).right, lessThan(accounts.left));
      expect(tester.takeException(), isNull);
    },
  );

  testLayouts(
    page,
    overrides: overrides,
    content: {
      for (final view in fakeSavedViews) view.name,
      ...{'1,204', '12', '3'},
    },
  );
}

/// Labels and tooltips in the order a screen reader meets them.
List<String> _readingOrder(WidgetTester tester) {
  final texts = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    for (final text in [data.label, data.tooltip]) {
      if (text.isNotEmpty) texts.add(text);
    }
    for (final child in node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    )) {
      visit(child);
    }
  }

  visit(tester.getSemantics(find.byType(SidePanel)));
  return texts;
}
