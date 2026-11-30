import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// From this width on, there is room for things side by side.
const wideWidth = 600.0;

/// From this width on, the panel is shown unless the user hides it.
const _panelWidth = 840.0;

/// Whether the window has the layout for tablets.
bool isWide(BuildContext context) => MediaQuery.widthOf(context) >= wideWidth;

/// Whether the user wants the panel with the main menu, or null as long as they
/// have not said.
final menuPanelNotifierProvider = NotifierProvider<MenuPanelNotifier, bool?>(
  MenuPanelNotifier.new,
);

class MenuPanelNotifier extends Notifier<bool?> {
  @override
  bool? build() => null;

  void show() => state = true;

  void hide() => state = false;
}

/// Whether the main menu is at the side.
bool isMenuPanelShown(BuildContext context, WidgetRef ref) {
  final wanted = ref.watch(menuPanelNotifierProvider);
  return isWide(context) &&
      (wanted ?? MediaQuery.widthOf(context) >= _panelWidth);
}

/// Whether pages have to offer a [ShowMenuButton].
bool isMenuPanelHidden(BuildContext context, WidgetRef ref) =>
    !isMenuPanelShown(context, ref) && isWide(context);

/// Brings back the panel. Not there when there is nothing to bring back.
class ShowMenuButton extends ConsumerWidget {
  const ShowMenuButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isMenuPanelHidden(context, ref)) return const SizedBox.shrink();

    return IconButton(
      icon: const Icon(Icons.menu),
      tooltip: AppLocalizations.of(context).showMenu,
      onPressed: ref.read(menuPanelNotifierProvider.notifier).show,
    );
  }
}
