import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/login/presentation/login_page.dart';

final loginRoutes = <RouteBase>[
  GoRoute(path: AppPaths.login, builder: (_, _) => const LoginPage()),
];
