import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The entries of the main menu, in order.
enum MenuEntry {
  dashboard(AppPaths.dashboard, Icons.dashboard_outlined),
  documents('', Icons.description_outlined),
  inbox('inbox', Icons.inbox_outlined),
  savedViews(AppPaths.views, Icons.bookmark_outline),
  tags(AppPaths.tags, Icons.sell_outlined),
  correspondents(AppPaths.correspondents, Icons.person_outline),
  types('types', Icons.view_agenda_outlined),
  storage('storage', Icons.folder_outlined),
  settings(AppPaths.settings, Icons.tune);

  const MenuEntry(this.path, this.icon);

  /// Below the address of the account. Empty for the page that the app starts
  /// on.
  final String path;

  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    dashboard => l10n.menuDashboard,
    documents => l10n.menuDocuments,
    inbox => l10n.menuInbox,
    savedViews => l10n.menuSavedViews,
    tags => l10n.menuTags,
    correspondents => l10n.menuCorrespondents,
    types => l10n.menuTypes,
    storage => l10n.menuStorage,
    settings => l10n.menuSettings,
  };
}
