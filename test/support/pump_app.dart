import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

extension PumpApp on WidgetTester {
  /// Shows [home] in an app with the real localizations.
  Future<void> pumpApp(
    Widget home, {
    Locale locale = const Locale('en'),
    TextDirection textDirection = TextDirection.ltr,
    List<Override> overrides = const [],
    ThemeData? theme,
    bool settle = true,
  }) async {
    const supported = [...AppLocalizations.supportedLocales, pseudoLocale];
    if (!supported.contains(locale)) {
      throw ArgumentError.value(locale, 'locale', 'The app does not have it');
    }

    await pumpWidget(
      ProviderScope(
        // A new scope, also when a test calls this twice.
        key: UniqueKey(),
        retry: noRetry,
        overrides: overrides,
        child: MaterialApp(
          theme: theme,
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
      ),
    );
    if (settle) {
      await pumpAndSettle();
    } else {
      await pump();
    }
  }

  /// The visible text that did not come from the pseudo-locale, whose messages
  /// are all in square brackets. Leaves out [content], which is not translated.
  List<String> unlocalizedText({Set<String> content = const {}}) {
    return [
      for (final widget in widgetList<RichText>(find.byType(RichText)))
        if (widget.text.toPlainText() case final text
            when text.trim().isNotEmpty &&
                !content.contains(text) &&
                !_isIcon(text) &&
                !(text.startsWith('[') && text.endsWith(']')))
          text,
    ];
  }
}

/// Icons are characters that Unicode leaves to fonts.
bool _isIcon(String text) => text.runes.every(
  (rune) => rune >= 0xE000 && rune <= 0xF8FF || rune >= 0xF0000,
);
