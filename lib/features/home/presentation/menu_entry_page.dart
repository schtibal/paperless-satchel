import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// Stands for a page of the main menu that has not been built yet.
class MenuEntryPage extends ConsumerWidget {
  const MenuEntryPage({required this.entry, super.key});

  final MenuEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isMenuPanelHidden(context, ref)
            ? const ShowMenuButton()
            : null,
        title: Text(entry.label(l10n)),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(l10n.notAvailableYet, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
