import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_page.dart';

/// The page of tags, below the pages of an account, as an entry of the main
/// menu. The [otherRoutes] are below it.
GoRoute tagsRoute(List<RouteBase> otherRoutes) => GoRoute(
  path: AppPaths.tags,
  pageBuilder: (context, state) {
    final accountId = state.pathParameters[AppPaths.account]!;
    return NoTransitionPage<void>(
      key: state.pageKey,
      child: TagsPage(
        accountId: accountId,
        onOpen: (id) => context.go(AppPaths.tag(accountId, id)),
      ),
    );
  },
  routes: otherRoutes,
);
