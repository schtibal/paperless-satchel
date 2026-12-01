import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/tags/domain/tag_sort.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Lets the user choose the order of the list. Disabled without [onSelected].
class TagSortButton extends StatelessWidget {
  const TagSortButton({
    required this.sort,
    required this.onSelected,
    super.key,
  });

  final TagSort sort;
  final void Function(TagSort sort)? onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopupMenuButton<TagSort>(
      icon: const Icon(Icons.sort),
      tooltip: l10n.sort,
      enabled: onSelected != null,
      // The router closes what is there when the account changes.
      useRootNavigator: true,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final key in TagSortKey.values)
          CheckedPopupMenuItem(
            value: sort.copyWith(key: key),
            checked: key == sort.key,
            child: Text(switch (key) {
              TagSortKey.name => l10n.sortName,
              TagSortKey.documentCount => l10n.sortDocumentCount,
            }),
          ),
        const PopupMenuDivider(),
        for (final descending in [false, true])
          CheckedPopupMenuItem(
            value: sort.copyWith(descending: descending),
            checked: descending == sort.descending,
            child: Text(descending ? l10n.sortDescending : l10n.sortAscending),
          ),
      ],
    );
  }
}
