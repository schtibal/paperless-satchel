import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/startup/presentation/loading_page.dart';
import 'package:paperless_satchel/features/startup/presentation/storage_error_page.dart';

final startupRoutes = <RouteBase>[
  GoRoute(path: AppPaths.loading, builder: (_, _) => const LoadingPage()),
  GoRoute(
    path: AppPaths.storageError,
    builder: (_, _) => const StorageErrorPage(),
  ),
];
