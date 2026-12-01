import 'package:flutter/widgets.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

AuthTexts authTexts(AppLocalizations l10n) => AuthTexts(
  title: l10n.unlock,
  reason: l10n.unlockReason,
  cancel: l10n.cancel,
);

/// In the language of the device, for prompts that no page asks for.
AuthTexts deviceAuthTexts() => authTexts(
  lookupAppLocalizations(
    basicLocaleListResolution(
      WidgetsBinding.instance.platformDispatcher.locales,
      AppLocalizations.supportedLocales,
    ),
  ),
);
