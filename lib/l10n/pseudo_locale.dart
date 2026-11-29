import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/pseudo_localizations.dart';

/// Longer, accented text for development and tests. Run the app with
/// `--dart-define=SATCHEL_PSEUDO=true` to see it. Never in release builds.
const pseudoLocale = Locale('en', 'XA');

const pseudoLocaleRequested = bool.fromEnvironment('SATCHEL_PSEUDO');

class PseudoLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const PseudoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale == pseudoLocale;

  @override
  Future<AppLocalizations> load(Locale locale) {
    // Created inside a constant condition, so that the compiler leaves the class
    // out of release builds. Code after an early exit would be kept.
    if (!kReleaseMode) {
      return SynchronousFuture(AppLocalizationsEnXa());
    }
    throw UnsupportedError('The pseudo-locale is not in release builds.');
  }

  @override
  bool shouldReload(PseudoLocalizationsDelegate old) => false;
}
