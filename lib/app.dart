import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

class SatchelApp extends StatelessWidget {
  const SatchelApp({super.key, this.usePseudoLocale = pseudoLocaleRequested});

  /// Ignored in release builds.
  final bool usePseudoLocale;

  @override
  Widget build(BuildContext context) {
    final pseudo = !kReleaseMode && usePseudoLocale;

    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      // The generated list covers the old Material library, not material_ui.
      localizationsDelegates: [
        if (pseudo) const PseudoLocalizationsDelegate(),
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      locale: pseudo ? pseudoLocale : null,
      supportedLocales: [
        ...AppLocalizations.supportedLocales,
        if (pseudo) pseudoLocale,
      ],
      home: const HomePage(),
    );
  }
}
