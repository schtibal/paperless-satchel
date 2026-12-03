import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_item.dart';
import 'package:paperless_satchel/features/home/presentation/saved_views_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The main menu: beside the page in a wide window, over it in a narrow one.
class SidePanel extends StatelessWidget {
  const SidePanel({
    required this.accountId,
    required this.selected,
    required this.onSelect,
    required this.onSelectView,
    required this.onHide,
    this.selectedView,
    this.onAccounts,
    super.key,
  });

  static const width = 288.0;

  final String accountId;

  final MenuEntry selected;

  /// The saved view that is shown, if [selected] is Saved views.
  final int? selectedView;

  final void Function(MenuEntry entry) onSelect;
  final void Function(int viewId) onSelectView;
  final VoidCallback onHide;

  /// Replaces opening the list of accounts directly.
  final VoidCallback? onAccounts;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return SizedBox(
      width: width,
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.menu_open),
                    tooltip: l10n.hideMenu,
                    onPressed: onHide,
                  ),
                  const SizedBox(width: 8),
                  // Its own node, so that it is read between the buttons.
                  Expanded(
                    child: Semantics(
                      container: true,
                      child: Text(
                        l10n.appTitle,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  ),
                  AccountMenuButton(onPressed: onAccounts),
                ],
              ),
              const SizedBox(height: 12),
              for (final entry in MenuEntry.values)
                if (entry == MenuEntry.savedViews)
                  SavedViewsEntry(
                    accountId: accountId,
                    selectedView: selected == entry ? selectedView : null,
                    onSelect: onSelectView,
                  )
                else
                  MenuItem(
                    icon: entry.icon,
                    label: entry.label(l10n),
                    selected: entry == selected,
                    onTap: () => onSelect(entry),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
