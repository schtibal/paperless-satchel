import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_switch.dart';
import 'package:paperless_satchel/features/settings/presentation/lock_slider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final isOn = ref.watch(lockNotifierProvider.select((state) => state.isOn));
    final available = ref.watch(deviceAuthAvailableProvider).value;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isMenuPanelHidden(context, ref)
            ? const ShowMenuButton()
            : null,
        title: Text(l10n.menuSettings),
      ),
      body: ListView(
        children: [
          if (isOn || available == true) ...const [
            LockSwitch(),
            LockSlider(),
          ] else if (available == false)
            ListTile(title: Text(l10n.lockNeedsScreenLock)),
        ],
      ),
    );
  }
}
