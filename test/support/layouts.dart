import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/theme.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

import 'pump_app.dart';

/// How a page is shown.
enum Layout { pseudoLocale, rightToLeft, largeText, smallScreen, dark, all }

const layouts = Layout.values;

/// Declares a test for each layout that [page] can be used in it.
void testLayouts(
  Widget Function() page, {
  List<Override> Function()? overrides,
  Future<void> Function(WidgetTester tester)? open,
  Set<String> content = const {},
  bool settle = true,
}) {
  for (final layout in layouts) {
    testWidgets('can be used: ${layout.name}', (tester) async {
      await checkLayout(
        tester,
        layout,
        page,
        overrides: overrides,
        open: open,
        content: content,
        settle: settle,
      );
    });
  }
}

/// Fails unless [page] can be used in [layout]: there is room, all text but
/// [content] is localized, and buttons can be tapped and are read out.
Future<void> checkLayout(
  WidgetTester tester,
  Layout layout,
  Widget Function() page, {
  List<Override> Function()? overrides,
  Future<void> Function(WidgetTester tester)? open,
  Set<String> content = const {},
  bool settle = true,
}) async {
  final all = layout == Layout.all;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = all || layout == Layout.smallScreen
      ? const Size(320, 568)
      : const Size(412, 915);
  addTearDown(tester.view.reset);
  if (all || layout == Layout.largeText) {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  final semantics = tester.ensureSemantics();
  try {
    await tester.pumpApp(
      page(),
      locale: pseudoLocale,
      textDirection: all || layout == Layout.rightToLeft
          ? TextDirection.rtl
          : TextDirection.ltr,
      overrides: overrides?.call() ?? const [],
      theme: appTheme(
        all || layout == Layout.dark ? Brightness.dark : Brightness.light,
      ),
      settle: settle,
    );
    await open?.call(tester);

    expect(tester.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is RichText || widget is ProgressIndicator,
      ),
      findsWidgets,
      reason: 'The page is empty',
    );
    expect(tester.unlocalizedText(content: content), isEmpty);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  } finally {
    semantics.dispose();
  }
}
