import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Lets the user choose the order of the list.
class SortButton extends StatelessWidget {
  const SortButton({required this.sort, required this.onSelected, super.key});

  final CorrespondentSort sort;
  final void Function(CorrespondentSort sort) onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopupMenuButton<CorrespondentSort>(
      icon: const Icon(Icons.sort),
      tooltip: l10n.sort,
      // The router closes what is there when the account changes.
      useRootNavigator: true,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final key in CorrespondentSortKey.values)
          CheckedPopupMenuItem(
            value: sort.copyWith(key: key),
            checked: key == sort.key,
            child: Text(switch (key) {
              CorrespondentSortKey.name => l10n.sortName,
              CorrespondentSortKey.documentCount => l10n.sortDocumentCount,
              CorrespondentSortKey.lastDocument => l10n.sortLastDocument,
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
