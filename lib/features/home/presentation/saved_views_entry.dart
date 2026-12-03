import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_item.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/features/saved_views/presentation/view_icons.dart';
import 'package:paperless_satchel/features/saved_views/presentation/views_expanded_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// How far the views are indented below the entry.
const _indent = 16.0;

/// Saved views in the main menu: expands to list the views that the user chose
/// for the sidebar in the web app.
class SavedViewsEntry extends ConsumerWidget {
  const SavedViewsEntry({
    required this.accountId,
    required this.selectedView,
    required this.onSelect,
    super.key,
  });

  final String accountId;

  /// The view that is shown, if one is.
  final int? selectedView;

  final void Function(int viewId) onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final expanded = ref.watch(viewsExpandedNotifierProvider).value ?? true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MenuItem(
          icon: MenuEntry.savedViews.icon,
          label: MenuEntry.savedViews.label(l10n),
          selected: false,
          expanded: expanded,
          trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
          onTap: () {
            unawaited(
              ref.read(viewsExpandedNotifierProvider.notifier).toggle(),
            );
            if (!expanded) {
              unawaited(
                ref
                    .read(savedViewsNotifierProvider(accountId).notifier)
                    .refresh(quiet: true),
              );
            }
          },
        ),
        if (expanded) ..._views(context, ref, l10n),
      ],
    );
  }

  List<Widget> _views(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l10n,
  ) {
    final state = ref.watch(savedViewsNotifierProvider(accountId));
    final views = state.sidebar;
    if (views.isEmpty) {
      if (!state.read || (state.loading && !state.fetched)) {
        return [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  semanticsLabel: l10n.loading,
                ),
              ),
            ),
          ),
        ];
      }
      return [
        _Note(
          state.error != null && !state.fetched
              ? l10n.savedViewsError
              : l10n.savedViewsNone,
        ),
      ];
    }
    return [
      for (final view in views)
        _ViewItem(
          view: view,
          count: state.settings.showCounts ? state.counts[view.id] : null,
          selected: view.id == selectedView,
          onTap: () => onSelect(view.id),
        ),
    ];
  }
}

class _ViewItem extends StatelessWidget {
  const _ViewItem({
    required this.view,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final SavedView view;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = this.count;

    return MenuItem(
      icon: viewIcon(view.icon),
      label: view.name,
      selected: selected,
      indent: _indent,
      oneLine: true,
      semanticsLabel: count == null
          ? view.name
          : l10n.savedViewWithCount(view.name, count),
      trailing: count == null ? null : _Count(l10n.savedViewCount(count)),
      onTap: onTap,
    );
  }
}

/// How many documents a view has.
class _Count extends StatelessWidget {
  const _Count(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Text(
      text,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// Says something instead of the views.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Its own node, so that it is read after the entry.
    return Semantics(
      container: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(16 + _indent, 8, 16, 16),
        child: Text(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
