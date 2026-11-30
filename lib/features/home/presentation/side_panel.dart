import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The main menu at the side of a wide window.
class SidePanel extends ConsumerWidget {
  const SidePanel({required this.selected, required this.onSelect, super.key});

  static const width = 288.0;

  final MenuEntry selected;
  final void Function(MenuEntry entry) onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                    onPressed: ref
                        .read(menuPanelNotifierProvider.notifier)
                        .hide,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.appTitle,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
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
