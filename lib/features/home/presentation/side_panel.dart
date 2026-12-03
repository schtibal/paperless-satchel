import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The main menu: beside the page in a wide window, over it in a narrow one.
class SidePanel extends StatelessWidget {
  const SidePanel({
    required this.selected,
    required this.onSelect,
    required this.onHide,
    this.onAccounts,
    super.key,
  });

  static const width = 288.0;

  final MenuEntry selected;
  final void Function(MenuEntry entry) onSelect;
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
                _Item(
                  entry: entry,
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

class _Item extends StatelessWidget {
  const _Item({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final MenuEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = selected
        ? colors.onSecondaryContainer
        : colors.onSurfaceVariant;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.secondaryContainer : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Icon(entry.icon, color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      entry.label(AppLocalizations.of(context)),
                      style: theme.textTheme.labelLarge?.copyWith(color: color),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
