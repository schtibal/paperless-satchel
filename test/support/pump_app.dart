import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

extension PumpApp on WidgetTester {
  /// Shows [home] in an app with the real localizations.
  Future<void> pumpApp(
    Widget home, {
    Locale locale = const Locale('en'),
    TextDirection textDirection = TextDirection.ltr,
  }) async {
    const supported = [...AppLocalizations.supportedLocales, pseudoLocale];
    if (!supported.contains(locale)) {
      throw ArgumentError.value(locale, 'locale', 'The app does not have it');
    }

    await pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: supported,
        localizationsDelegates: const [
          PseudoLocalizationsDelegate(),
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) =>
            Directionality(textDirection: textDirection, child: child!),
        home: home,
      ),
    );
    await pumpAndSettle();
  }

  /// The visible text that did not come from the pseudo-locale, whose messages
  /// are all in square brackets.
  List<String> unlocalizedText() {
    return [
      for (final widget in widgetList<RichText>(find.byType(RichText)))
        if (widget.text.toPlainText() case final text
            when text.trim().isNotEmpty &&
                !(text.startsWith('[') && text.endsWith(']')))
          text,
    ];
  }
}
