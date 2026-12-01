import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_notifier.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_correspondents.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

/// Choosing a filter and an order.
void main() {
  late _Recording fake;
  CorrespondentsPage page() =>
      CorrespondentsPage(accountId: 'a', onOpen: (_) {});

  setUp(() => fake = _Recording());

  Future<void> pump(WidgetTester tester, {Size size = phone}) {
    tester.setWindow(size);
    return tester.pumpApp(page(), overrides: [correspondentsOverride(fake)]);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, {bool active = false}) =>
      tap(tester, find.byTooltip(active ? _l10n.filterActive : _l10n.filter));

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.ensureVisible(find.widgetWithText(TextField, label));
    await tester.enterText(find.widgetWithText(TextField, label), text);
    await tester.pumpAndSettle();
  }

  Future<void> apply(WidgetTester tester) =>
      tap(tester, find.text(_l10n.filterApply));

  for (final size in [phone, tablet]) {
    testWidgets('filters by name at $size', (tester) async {
      await pump(tester, size: size);
      await open(tester);
      await type(tester, _l10n.filterName, 'muller');
      expect(fake.filters, isEmpty, reason: 'Nothing happens while typing');
      await apply(tester);
      expect(fake.filters, [const CorrespondentFilter(name: 'muller')]);
      expect(find.text('Nobody'), findsNothing);
      expect(find.textContaining('Müller'), findsOneWidget);
      expect(find.byTooltip(_l10n.filterActive), findsOneWidget);
    });

    testWidgets('sorts at $size', (tester) async {
      await pump(tester, size: size);
      for (final (text, sort) in [
        (
          _l10n.sortDocumentCount,
          const CorrespondentSort(key: CorrespondentSortKey.documentCount),
        ),
        (
          _l10n.sortDescending,
          const CorrespondentSort(
            key: CorrespondentSortKey.documentCount,
            descending: true,
          ),
        ),
        (
          _l10n.sortLastDocument,
          const CorrespondentSort(
            key: CorrespondentSortKey.lastDocument,
            descending: true,
          ),
        ),
        (
          _l10n.sortAscending,
          const CorrespondentSort(key: CorrespondentSortKey.lastDocument),
        ),
        (_l10n.sortName, const CorrespondentSort()),
      ]) {
        await tap(tester, find.byTooltip(_l10n.sort));
        await tap(tester, find.text(text));
        expect(fake.sorts.last, sort);
      }
    });
  }

  testWidgets('marks the order that is chosen', (tester) async {
    await pump(tester);
    fake.sortBy(
      const CorrespondentSort(
        key: CorrespondentSortKey.lastDocument,
        descending: true,
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip(_l10n.sort));
    final checked = [
      for (final item in tester.widgetList<CheckedPopupMenuItem<Object?>>(
        find.byWidgetPredicate((widget) => widget is CheckedPopupMenuItem),
      ))
        item.checked,
    ];
    expect(checked, [false, false, true, false, true]);
  });

  testWidgets('filters by everything together', (tester) async {
    await pump(tester);
    await open(tester);
    await type(tester, _l10n.filterName, ' Northwind ');
    await type(tester, _l10n.filterMinDocuments, '2');
    await type(tester, _l10n.filterMaxDocuments, '2000');
    for (final (label, day) in [
      (_l10n.filterLastFrom, '2'),
      (_l10n.filterLastTo, '20'),
    ]) {
      await tap(tester, find.byTooltip(_l10n.chooseDate(label)));
      await tap(tester, find.text(day).last);
      await tap(tester, find.text('OK'));
    }
    await apply(tester);

    final now = DateTime.now();
    expect(
      fake.filters.single,
      CorrespondentFilter(
        name: 'Northwind',
        minCount: 2,
        maxCount: 2000,
        from: DateTime(now.year, now.month, 2),
        to: DateTime(now.year, now.month, 20),
      ),
    );
  });

  testWidgets('a date can be removed', (tester) async {
    fake.initial = CorrespondentFilter(from: DateTime(2026, 3, 1));
    await pump(tester);
    await open(tester, active: true);
    expect(find.text('Mar 1, 2026'), findsOneWidget);
    await tap(tester, find.byTooltip(_l10n.clearDate(_l10n.filterLastFrom)));
    expect(find.text('Mar 1, 2026'), findsNothing);
    await apply(tester);
    expect(fake.filters.single, const CorrespondentFilter());
  });

  testWidgets('shows the filter that is active, and clears it', (tester) async {
    fake.initial = const CorrespondentFilter(name: 'nobody', maxCount: 4);
    await pump(tester);
    await open(tester, active: true);
    expect(find.widgetWithText(TextField, 'nobody'), findsOneWidget);
    expect(find.widgetWithText(TextField, '4'), findsOneWidget);
    await tap(tester, find.text(_l10n.filterClear));
    expect(fake.filters.single, const CorrespondentFilter());
    expect(find.byTooltip(_l10n.filter), findsOneWidget);
    expect(find.text('Northwind Energy'), findsOneWidget);
  });

  testWidgets('cancelling changes nothing', (tester) async {
    await pump(tester);
    await open(tester);
    await type(tester, _l10n.filterName, 'muller');
    await tap(tester, find.text(_l10n.cancel));
    expect(fake.filters, isEmpty);
    expect(find.byTooltip(_l10n.filter), findsOneWidget);
  });

  testWidgets('numbers have only digits', (tester) async {
    await pump(tester);
    await open(tester);
    await type(tester, _l10n.filterMinDocuments, '-1x2.5');
    await apply(tester);
    expect(fake.filters.single, const CorrespondentFilter(minCount: 125));
  });

  testWidgets('can be applied with the keyboard', (tester) async {
    await pump(tester);
    await open(tester);
    await type(tester, _l10n.filterName, 'muller');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(fake.filters, [const CorrespondentFilter(name: 'muller')]);
  });

  testWidgets('what is typed can be seen above the keyboard', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester, size: const Size(320, 568));
    await open(tester);
    // As on a phone, with the status bar.
    tester.view.padding = const FakeViewPadding(top: 54);
    tester.view.viewInsets = const FakeViewPadding(bottom: 283);
    await tester.pumpAndSettle();
    for (final label in [_l10n.filterName, _l10n.filterMaxDocuments]) {
      await tester.showKeyboard(find.widgetWithText(TextField, label));
      await tester.enterText(find.widgetWithText(TextField, label), '1234');
      await tester.pumpAndSettle();
      final window = tester.getRect(
        find
            .ancestor(
              of: find.text('1234'),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
      );
      final text = tester.getRect(find.text('1234'));
      expect(text.top, greaterThanOrEqualTo(window.top));
      expect(text.bottom, lessThanOrEqualTo(window.bottom));
      expect(text.bottom, lessThanOrEqualTo(568 - 283));
      await tester.enterText(find.widgetWithText(TextField, label), '');
    }
  });

  group('the filter,', () {
    testLayouts(
      page,
      overrides: () => [correspondentsOverride(fake)],
      open: (tester) async {
        await tester.tap(find.byIcon(Icons.filter_alt_outlined));
        await tester.pumpAndSettle();
      },
      content: fakeCorrespondentText,
    );
  });

  group('the order,', () {
    testLayouts(
      page,
      overrides: () => [correspondentsOverride(fake)],
      open: (tester) async {
        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();
      },
      content: fakeCorrespondentText,
    );
  });
}

class _Recording extends FakeCorrespondents {
  CorrespondentFilter initial = const CorrespondentFilter();
  final filters = <CorrespondentFilter>[];
  final sorts = <CorrespondentSort>[];

  @override
  CorrespondentsState build() => super.build().copyWith(filter: initial);

  @override
  void filterBy(CorrespondentFilter filter) {
    filters.add(filter);
    super.filterBy(filter);
  }

  @override
  void sortBy(CorrespondentSort sort) {
    sorts.add(sort);
    super.sortBy(sort);
  }
}
