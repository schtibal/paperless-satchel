import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/bottom_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../../../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('the space between entries', () {
    test('is none when all fit', () {
      expect(cutOffSpace([80, 80, 80], 240), 0);
      expect(cutOffSpace([80, 80, 80], 500), 0);
    });

    test('is none when one is cut off already', () {
      expect(cutOffSpace([80, 80, 80], 200), 0);
    });

    test('moves an entry that would end at the edge', () {
      expect(cutOffSpace([80, 80, 80], 160), greaterThan(0));
    });

    for (final widths in [
      List.filled(8, 84.0),
      [84.0, 84.0, 90.0, 84.0, 104.0, 84.0, 84.0, 84.0],
      List.filled(8, 200.0),
    ]) {
      test('lets the edge cut through an entry: $widths', () {
        final total = widths.reduce((a, b) => a + b);
        for (var available = 300.0; available < 900; available++) {
          if (total <= available + widths.last / 4) continue;
          final space = cutOffSpace(widths, available);
          var start = 0.0;
          var shown = -1.0;
          for (final width in widths) {
            final end = start + width + space;
            if (available >= start && available < end) {
              shown = (available - start) / (end - start);
            }
            start = end;
          }
          expect(shown, inInclusiveRange(0.25, 0.75), reason: '$available');
        }
      });
    }
  });

  late List<MenuEntry> selected;

  Widget page([MenuEntry entry = MenuEntry.documents]) => Scaffold(
    bottomNavigationBar: BottomMenu(selected: entry, onSelect: selected.add),
  );

  setUp(() => selected = []);

  testWidgets('scrolls to the last entry, and selects it', (tester) async {
    tester.setWindow(phone);
    await tester.pumpApp(page());
    expect(
      tester.getCenter(find.text(_l10n.menuSettings)).dx,
      greaterThan(phone.width),
    );
    await tester.drag(find.byType(BottomMenu), const Offset(-1000, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l10n.menuSettings));
    expect(selected, [MenuEntry.settings]);
  });

  testWidgets('starts where the selected entry can be seen', (tester) async {
    tester.setWindow(phone);
    await tester.pumpApp(page(MenuEntry.settings));
    expect(
      tester.getCenter(find.text(_l10n.menuSettings)).dx,
      lessThan(phone.width),
    );
  });

  testWidgets('says which entry is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpApp(page());
    expect(
      tester.getSemantics(find.text(_l10n.menuDocuments)),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text(_l10n.menuInbox)),
      isSemantics(isButton: true, isSelected: false, hasTapAction: true),
    );
    semantics.dispose();
  });

  testLayouts(page);
}
