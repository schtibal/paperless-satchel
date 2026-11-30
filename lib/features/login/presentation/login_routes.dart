import 'package:flutter/widgets.dart';

import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/login/presentation/add_account_page.dart';
import 'package:paperless_satchel/features/login/presentation/login_page.dart';

List<RouteBase> loginRoutes(GlobalKey<NavigatorState> root) => [
  GoRoute(
    path: AppPaths.login,
    builder: (_, _) => const LoginPage(),
    routes: [addAccountRoute(root)],
  ),
];

/// Below the login page, and below the pages of an account. Above the main menu,
/// on the [root] navigator.
GoRoute addAccountRoute(GlobalKey<NavigatorState> root) => GoRoute(
  parentNavigatorKey: root,
  path: AppPaths.addAccount,
  builder: (_, _) => const AddAccountPage(),
);
