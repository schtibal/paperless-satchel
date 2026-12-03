import 'package:flutter/rendering.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/home/presentation/saved_views_entry.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/features/saved_views/presentation/views_expanded_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_saved_views.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

const _long = 'Everything about the house, the garden and the garage';

void main() {
  late List<int> chosen;
  late List<FakeSavedViews> notifiers;

  Widget page({int? selectedView}) => Scaffold(
    body: SizedBox(
      width: 288,
      child: ListView(
        children: [
          SavedViewsEntry(
            accountId: 'a',
            selectedView: selectedView,
            onSelect: chosen.add,
          ),
        ],
      ),
    ),
  );

  List<Override> overrides({SavedViewsState? views, bool expanded = true}) =>
      savedViewsOverrides(
        views: views == null ? null : (_) => views,
        expanded: expanded,
        created: notifiers.add,
      );

  Future<void> pump(
    WidgetTester tester, {
    SavedViewsState? views,
    bool expanded = true,
    int? selectedView,
    bool settle = true,
  }) => tester.pumpApp(
    page(selectedView: selectedView),
    overrides: overrides(views: views, expanded: expanded),
    settle: settle,
  );

  setUp(() {
    chosen = [];
    notifiers = [];
  });

  /// The texts below the entry, from the top.
  List<String> texts(WidgetTester tester) {
    final found = find.byType(Text).evaluate().map((element) {
      final text = element.widget as Text;
      return (tester.getTopLeft(find.byWidget(text)).dy, text.data ?? '');
    }).toList()..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, text) in found) text];
  }

  testWidgets('lists the sidebar views in order, with counts', (tester) async {
    await pump(tester);
    expect(texts(tester), [
      _l10n.menuSavedViews,
      'Unpaid',
      '1,204',
      _long,
      '3',
      'Bills',
      '12',
    ]);
    expect(find.text('Taxes'), findsNothing);
  });

  testWidgets('has the icon of each view', (tester) async {
    await pump(tester);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.byIcon(Icons.receipt_long_outlined), findsOneWidget);
    // The long one has none.
    expect(find.byIcon(Icons.filter_alt_outlined), findsOneWidget);
  });

  testWidgets('leaves out counts that are not known', (tester) async {
    await pump(tester, views: fakeViewsState.copyWith(counts: {4: 12}));
    expect(find.text('12'), findsOneWidget);
    expect(find.text('1,204'), findsNothing);
    expect(find.text('3'), findsNothing);
  });

  testWidgets('has no counts when the user turned them off', (tester) async {
    await pump(
      tester,
      views: fakeViewsState.copyWith(
        settings: fakeViewsState.settings.copyWith(showCounts: false),
      ),
    );
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('12'), findsNothing);
  });

  testWidgets('collapses and expands, and remembers it', (tester) async {
    await pump(tester);
    await tester.tap(find.text(_l10n.menuSavedViews));
    await tester.pumpAndSettle();
    expect(find.text('Unpaid'), findsNothing);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SavedViewsEntry)),
    );
    expect(container.read(viewsExpandedNotifierProvider).value, isFalse);

    await tester.tap(find.text(_l10n.menuSavedViews));
    await tester.pumpAndSettle();
    expect(find.text('Unpaid'), findsOneWidget);
    expect(container.read(viewsExpandedNotifierProvider).value, isTrue);
  });

  testWidgets('is collapsed when the user left it so', (tester) async {
    await pump(tester, expanded: false);
    expect(find.text(_l10n.menuSavedViews), findsOneWidget);
    expect(find.text('Unpaid'), findsNothing);
  });

  testWidgets('expanding asks the server quietly, collapsing not', (
    tester,
  ) async {
    await pump(tester, expanded: false);
    await tester.tap(find.text(_l10n.menuSavedViews));
    await tester.pumpAndSettle();
    expect(notifiers.single.refreshes, [true]);
    await tester.tap(find.text(_l10n.menuSavedViews));
    await tester.pumpAndSettle();
    expect(notifiers.single.refreshes, [true]);
  });

  testWidgets('choosing a view says which', (tester) async {
    await pump(tester);
    await tester.tap(find.text(_long));
    await tester.tap(find.text('Bills'));
    expect(chosen, [2, 4]);
  });

  testWidgets('says which view is chosen, and that it is expanded', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, selectedView: 9);
    expect(
      tester.getSemantics(find.text(_l10n.menuSavedViews)),
      isSemantics(
        isButton: true,
        hasExpandedState: true,
        isExpanded: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Unpaid')),
      isSemantics(
        label: _l10n.savedViewWithCount('Unpaid', 1204),
        isButton: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Bills')),
      isSemantics(
        label: _l10n.savedViewWithCount('Bills', 12),
        isButton: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('is read without a count when there is none', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, views: fakeViewsState.copyWith(counts: {}));
    expect(
      tester.getSemantics(find.text('Unpaid')),
      isSemantics(label: 'Unpaid', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testWidgets('cuts a long name with an ellipsis', (tester) async {
    await pump(tester);
    final text = tester.widget<Text>(find.text(_long));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long name has the room that the count leaves', (tester) async {
    await pump(tester);
    final name = tester.getRect(find.text(_long));
    final count = tester.getRect(find.text('3'));
    // From the name to the count, and the count at the end.
    expect(count.left - name.right, lessThan(16));
    expect(name.width, greaterThan(150));
  });

  testWidgets('says when no views are chosen, and where to choose them', (
    tester,
  ) async {
    await pump(
      tester,
      views: fakeViewsState.copyWith(settings: const ViewSettings()),
    );
    expect(find.text(_l10n.savedViewsNone), findsOneWidget);
  });

  testWidgets('the note is read after the entry', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(
      tester,
      views: fakeViewsState.copyWith(settings: const ViewSettings()),
    );
    final labels = <String>[];
    void visit(SemanticsNode node) {
      final label = node.getSemanticsData().label;
      if (label.isNotEmpty) labels.add(label);
      for (final child in node.debugListChildrenInOrder(
        DebugSemanticsDumpOrder.traversalOrder,
      )) {
        visit(child);
      }
    }

    visit(tester.getSemantics(find.byType(Scaffold)));
    expect(
      [
        for (final label in labels)
          if (label.contains(_l10n.savedViewsNone) ||
              label.contains(_l10n.menuSavedViews))
            label,
      ],
      [_l10n.menuSavedViews, _l10n.savedViewsNone],
    );
    semantics.dispose();
  });

  testWidgets('says nothing of that while the first answer is on the way', (
    tester,
  ) async {
    await pump(tester, views: const SavedViewsState(read: true), settle: false);
    await tester.pump();
    expect(find.text(_l10n.savedViewsNone), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('says when they could not be loaded', (tester) async {
    await pump(
      tester,
      views: const SavedViewsState(
        read: true,
        loading: false,
        error: NoConnectionException(),
      ),
    );
    expect(find.text(_l10n.savedViewsError), findsOneWidget);
  });

  testWidgets('shows the views of the device when the server fails', (
    tester,
  ) async {
    await pump(
      tester,
      views: fakeViewsState.copyWith(
        fetched: false,
        error: () => const NoConnectionException(),
      ),
    );
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text(_l10n.savedViewsError), findsNothing);
  });

  testWidgets('shows views that arrive', (tester) async {
    await pump(tester, views: const SavedViewsState(read: true), settle: false);
    notifiers.single.show(fakeViewsState);
    await tester.pumpAndSettle();
    expect(find.text('Unpaid'), findsOneWidget);
  });

  testLayouts(
    page,
    overrides: overrides,
    content: {
      for (final view in fakeSavedViews) view.name,
      // Numbers are formatted, not translated.
      '1,204', '12', '3',
    },
  );
}
