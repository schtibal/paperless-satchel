import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late List<MenuEntry> selected;
  late int hidden;

  Widget page() => Scaffold(
    body: SidePanel(
      selected: MenuEntry.documents,
      onSelect: selected.add,
      onHide: () => hidden++,
    ),
  );

  setUp(() {
    selected = [];
    hidden = 0;
  });

  testWidgets('says when it is to be hidden', (tester) async {
    await tester.pumpApp(page());
    await tester.tap(find.byTooltip(_l10n.hideMenu));
    expect(hidden, 1);
  });

  testWidgets('has every entry, and selects it', (tester) async {
    await tester.pumpApp(page());
    for (final entry in MenuEntry.values) {
      await tester.ensureVisible(find.text(entry.label(_l10n)));
      await tester.pump();
      await tester.tap(find.text(entry.label(_l10n)));
    }
    expect(selected, MenuEntry.values);
  });

  testWidgets('says which entry is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpApp(page());
    expect(
      tester.getSemantics(find.text(_l10n.menuDocuments)),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    semantics.dispose();
  });

  testLayouts(page);
}
