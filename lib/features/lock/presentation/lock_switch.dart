import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_texts.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Turns the lock on and off. Not there on a device without a screen lock,
/// unless the lock is on.
class LockSwitch extends ConsumerWidget {
  const LockSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isOn = ref.watch(lockNotifierProvider.select((state) => state.isOn));
    final available = ref.watch(deviceAuthAvailableProvider).value ?? false;
    if (!available && !isOn) return const SizedBox.shrink();

    return SwitchListTile(
      title: Text(l10n.lockSwitch),
      subtitle: Text(l10n.lockSwitchText),
      value: isOn,
      onChanged: (value) => _change(context, ref, value),
    );
  }

  Future<void> _change(BuildContext context, WidgetRef ref, bool value) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final lock = ref.read(lockNotifierProvider.notifier);
    String? message;
    try {
      if (!value) {
        await lock.setPeriod(LockPeriod.never);
      } else if (await lock.turnOn(authTexts(l10n)) != AuthResult.success) {
        message = l10n.lockNotTurnedOn;
      }
    } on Exception {
      message = l10n.settingNotSaved;
    }
    if (message == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}
