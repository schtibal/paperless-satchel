import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/settings/presentation/settings_page.dart';

/// Below the pages of an account, as an entry of the main menu.
final settingsRoute = GoRoute(
  path: AppPaths.settings,
  pageBuilder: (_, state) =>
      NoTransitionPage<void>(key: state.pageKey, child: const SettingsPage()),
);
