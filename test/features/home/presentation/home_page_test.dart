import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

void main() {
  testWidgets('shows the localized app name and subtitle', (tester) async {
    await tester.pumpWidget(const SatchelApp());

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.appTitle), findsOneWidget);
    expect(find.text(l10n.appSubtitle), findsOneWidget);
  });

  testWidgets('falls back to English for an unsupported device language', (
    tester,
  ) async {
    tester.platformDispatcher.localesTestValue = const [Locale('tlh')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);

    await tester.pumpWidget(const SatchelApp());

    final context = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(context), const Locale('en'));
  });
}
