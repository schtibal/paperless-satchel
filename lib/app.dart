import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

class SatchelApp extends StatelessWidget {
  const SatchelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      // The generated list covers the old Material library, not material_ui.
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomePage(),
    );
  }
}
