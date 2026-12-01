import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Shows how documents are shown, and lets the user choose.
class DocumentsViewButton extends StatelessWidget {
  const DocumentsViewButton({
    required this.view,
    required this.onSelected,
    super.key,
  });

  final DocumentsView view;
  final void Function(DocumentsView view) onSelected;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopupMenuButton<DocumentsView>(
      icon: Icon(switch (view) {
        DocumentsView.list => Icons.view_headline,
        DocumentsView.compact => Icons.view_list,
        DocumentsView.thumbnails => Icons.grid_view,
      }),
      tooltip: l10n.documentsViewButton(_name(l10n, view)),
      // The router closes what is there when the account changes.
      useRootNavigator: true,
      onSelected: onSelected,
      itemBuilder: (_) => [
        for (final value in DocumentsView.values)
          CheckedPopupMenuItem(
            value: value,
            checked: value == view,
            child: Text(_name(l10n, value)),
          ),
      ],
    );
  }

  static String _name(AppLocalizations l10n, DocumentsView view) =>
      switch (view) {
        DocumentsView.list => l10n.documentsViewList,
        DocumentsView.compact => l10n.documentsViewCompact,
        DocumentsView.thumbnails => l10n.documentsViewThumbnails,
      };
}
