import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

import '../support/pump_app.dart';
import '../support/window_size.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late bool wide;
  late bool shown;
  late WidgetRef widgetRef;

  Future<void> pump(WidgetTester tester, Size size) async {
    tester.setWindow(size);
    await tester.pumpApp(
      Consumer(
        builder: (context, ref, _) {
          widgetRef = ref;
          wide = isWide(context);
          shown = isMenuPanelShown(context, ref);
          return const Scaffold(body: ShowMenuButton());
        },
      ),
    );
  }

  for (final (width, isWide, isShown) in [
    (320.0, false, false),
    (599.0, false, false),
    (600.0, true, false),
    (839.0, true, false),
    (840.0, true, true),
    (1280.0, true, true),
  ]) {
    testWidgets('a window of $width', (tester) async {
      await pump(tester, Size(width, 800));
      expect(wide, isWide);
      expect(shown, isShown);
      expect(
        find.byTooltip(_l10n.showMenu),
        isShown ? findsNothing : findsOneWidget,
      );
    });
  }

  testWidgets('the panel can be hidden and shown', (tester) async {
    await pump(tester, tablet);
    widgetRef.read(menuPanelNotifierProvider.notifier).hide();
    await tester.pump();
    expect(shown, isFalse);
    await tester.tap(find.byTooltip(_l10n.showMenu));
    await tester.pump();
    expect(shown, isTrue);
  });

  testWidgets('the panel stays as the user left it when the width changes', (
    tester,
  ) async {
    await pump(tester, uprightTablet);
    await tester.tap(find.byTooltip(_l10n.showMenu));
    tester.setWindow(phone);
    await tester.pump();
    expect(shown, isFalse);
    tester.setWindow(uprightTablet);
    await tester.pump();
    expect(shown, isTrue);
  });

  testWidgets('in a narrow window the button opens the menu, and leaves the '
      'panel as it was', (tester) async {
    var opened = 0;
    tester.setWindow(phone);
    await tester.pumpApp(
      MenuOpener(
        open: () => opened++,
        child: Consumer(
          builder: (_, ref, _) {
            widgetRef = ref;
            return const Scaffold(body: ShowMenuButton());
          },
        ),
      ),
    );
    await tester.tap(find.byTooltip(_l10n.showMenu));
    await tester.pump();
    expect(opened, 1);
    expect(widgetRef.read(menuPanelNotifierProvider), isNull);

    tester.setWindow(uprightTablet);
    await tester.pump();
    await tester.tap(find.byTooltip(_l10n.showMenu));
    await tester.pump();
    expect(opened, 1);
    expect(widgetRef.read(menuPanelNotifierProvider), isTrue);
  });
}
