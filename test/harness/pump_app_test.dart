import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

import '../support/pump_app.dart';

Widget _title() => Builder(
  builder: (context) => Text(AppLocalizations.of(context).appSubtitle),
);

void main() {
  testWidgets('uses English from left to right by default', (tester) async {
    await tester.pumpApp(_title());

    final context = tester.element(find.byType(Text));
    expect(Localizations.localeOf(context), const Locale('en'));
    expect(Directionality.of(context), TextDirection.ltr);
    expect(find.text('For Paperless-ngx servers'), findsOneWidget);
  });

  testWidgets('can lay out from right to left', (tester) async {
    await tester.pumpApp(_title(), textDirection: TextDirection.rtl);

    final context = tester.element(find.byType(Text));
    expect(Directionality.of(context), TextDirection.rtl);
  });

  testWidgets('can use the pseudo-locale', (tester) async {
    await tester.pumpApp(_title(), locale: pseudoLocale);

    expect(find.text('For Paperless-ngx servers'), findsNothing);
    expect(tester.unlocalizedText(), isEmpty);
  });

  testWidgets('rejects a locale that the app does not have', (tester) async {
    await expectLater(
      tester.pumpApp(_title(), locale: const Locale('tlh')),
      throwsArgumentError,
    );
  });

  testWidgets('can replace providers, also a second time', (tester) async {
    final provider = Provider((ref) => 'real');
    final home = Consumer(builder: (_, ref, _) => Text(ref.watch(provider)));
    for (final value in ['first', 'second']) {
      await tester.pumpApp(
        home,
        overrides: [provider.overrideWithValue(value)],
      );
      expect(find.text(value), findsOneWidget);
    }
  });

  group('unlocalizedText', () {
    testWidgets('leaves out icons and what is said to be content', (
      tester,
    ) async {
      await tester.pumpApp(
        const Column(children: [Icon(Icons.abc), Text('anna'), Text('Missed')]),
        locale: pseudoLocale,
      );

      expect(tester.unlocalizedText(content: {'anna'}), ['Missed']);
    });

    testWidgets('finds text that is not from the pseudo-locale', (
      tester,
    ) async {
      await tester.pumpApp(
        Column(children: [_title(), const Text('Missed')]),
        locale: pseudoLocale,
      );

      expect(tester.unlocalizedText(), ['Missed']);
    });

    testWidgets('finds it inside rich text', (tester) async {
      await tester.pumpApp(
        const Text.rich(TextSpan(text: 'Missed')),
        locale: pseudoLocale,
      );

      expect(tester.unlocalizedText(), ['Missed']);
    });
  });
}
