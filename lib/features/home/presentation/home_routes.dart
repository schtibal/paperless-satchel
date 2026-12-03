import 'package:flutter/foundation.dart';

import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry_page.dart';

/// The main menu around [dashboard], [accountRoute] and the pages below them.
ShellRoute homeRoute(GoRoute dashboard, GoRoute accountRoute) => ShellRoute(
  builder: (_, state, child) {
    final accountId = state.pathParameters[AppPaths.account]!;
    final below = state.uri.pathSegments.skip(2).firstOrNull;
    return HomePage(
      selectedView: below == AppPaths.views
          ? int.tryParse(state.pathParameters[AppPaths.viewId] ?? '')
          : null,
      // Nothing of one account's page is kept for another.
      key: ValueKey('home-$accountId'),
      accountId: accountId,
      selected: MenuEntry.values.firstWhere(
        (entry) => entry.path == below,
        orElse: () => MenuEntry.documents,
      ),
      child: child,
    );
  },
  routes: [dashboard, accountRoute],
);

/// The pages of the main menu that have not been built yet.
final menuEntryRoutes = <RouteBase>[
  for (final entry in MenuEntry.values)
    if (!const {
      MenuEntry.dashboard,
      MenuEntry.documents,
      MenuEntry.savedViews,
      MenuEntry.tags,
      MenuEntry.correspondents,
      MenuEntry.settings,
    }.contains(entry))
      GoRoute(
        path: entry.path,
        pageBuilder: (_, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: MenuEntryPage(entry: entry),
        ),
      ),
];
