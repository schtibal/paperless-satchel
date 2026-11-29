import 'package:flutter/material.dart';

import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

class SatchelApp extends StatelessWidget {
  const SatchelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomePage(),
    );
  }
}
