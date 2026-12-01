import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_page.dart';

/// The list, below the pages of an account, as an entry of the main menu. The
/// [otherRoutes] are below it.
GoRoute correspondentsRoute(List<RouteBase> otherRoutes) => GoRoute(
  path: AppPaths.correspondents,
  pageBuilder: (context, state) {
    final accountId = state.pathParameters[AppPaths.account]!;
    return NoTransitionPage<void>(
      key: state.pageKey,
      child: CorrespondentsPage(
        accountId: accountId,
        onOpen: (id) => context.go(AppPaths.correspondent(accountId, id)),
      ),
    );
  },
  routes: otherRoutes,
);
