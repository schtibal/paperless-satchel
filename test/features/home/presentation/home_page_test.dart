import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

import '../../../support/pump_app.dart';

void main() {
  testWidgets('shows the localized app name and subtitle', (tester) async {
    await tester.pumpApp(const HomePage());

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.appTitle), findsOneWidget);
    expect(find.text(l10n.appSubtitle), findsOneWidget);
  });

  testWidgets('has only localized text, and room for longer text', (
    tester,
  ) async {
    await tester.pumpApp(const HomePage(), locale: pseudoLocale);

    expect(tester.unlocalizedText(), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('puts the title on the right in right-to-left layouts', (
    tester,
  ) async {
    Future<double> titleCenter(TextDirection direction) async {
      await tester.pumpApp(const HomePage(), textDirection: direction);
      return tester
          .getCenter(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byType(Text),
            ),
          )
          .dx;
    }

    final middle =
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2;
    expect(await titleCenter(TextDirection.ltr), lessThan(middle));
    expect(await titleCenter(TextDirection.rtl), greaterThan(middle));
  });

  group('the app', () {
    testWidgets('falls back to English for an unsupported device language', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('tlh')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(const SatchelApp());

      final context = tester.element(find.byType(Scaffold));
      expect(Localizations.localeOf(context), const Locale('en'));
    });

    testWidgets('can translate built-in Material text', (tester) async {
      await tester.pumpWidget(const SatchelApp());

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      final delegates = app.localizationsDelegates!
          .whereType<LocalizationsDelegate<MaterialLocalizations>>();
      expect(delegates.any((d) => d.isSupported(const Locale('de'))), isTrue);
    });

    testWidgets('does not offer the pseudo-locale by default', (tester) async {
      await tester.pumpWidget(const SatchelApp());

      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.supportedLocales, isNot(contains(pseudoLocale)));
    });

    testWidgets('can use the pseudo-locale in development', (tester) async {
      await tester.pumpWidget(const SatchelApp(usePseudoLocale: true));

      expect(tester.unlocalizedText(), isEmpty);
    });
  });
}
