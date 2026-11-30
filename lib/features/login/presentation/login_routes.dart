import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/login/presentation/add_account_page.dart';
import 'package:paperless_satchel/features/login/presentation/login_page.dart';

final loginRoutes = <RouteBase>[
  GoRoute(
    path: AppPaths.login,
    builder: (_, _) => const LoginPage(),
    routes: [addAccountRoute],
  ),
];

/// Below the login page, and below the pages of an account.
final addAccountRoute = GoRoute(
  path: AppPaths.addAccount,
  builder: (_, _) => const AddAccountPage(),
);
