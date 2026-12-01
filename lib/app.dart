import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app_router.dart';
import 'package:paperless_satchel/core/theme.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_gate.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

class SatchelApp extends ConsumerWidget {
  const SatchelApp({super.key, this.usePseudoLocale = pseudoLocaleRequested});

  /// Ignored in release builds.
  final bool usePseudoLocale;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pseudo = !kReleaseMode && usePseudoLocale;

    return MaterialApp.router(
      routerConfig: ref.watch(appRouterProvider),
      // Around the navigator, so that dialogs are locked too.
      builder: (_, child) => LockGate(child: child!),
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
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
    );
  }
}
