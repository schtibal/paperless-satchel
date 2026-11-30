import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  testWidgets('says that it is not available yet', (tester) async {
    await tester.pumpApp(const MenuEntryPage(entry: MenuEntry.tags));
    expect(find.text(_l10n.menuTags), findsOneWidget);
    expect(find.text(_l10n.notAvailableYet), findsOneWidget);
  });

  testLayouts(() => const MenuEntryPage(entry: MenuEntry.correspondents));
}
