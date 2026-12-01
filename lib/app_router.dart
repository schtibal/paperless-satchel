import 'package:flutter/widgets.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondents_routes.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_routes.dart';
import 'package:paperless_satchel/features/home/presentation/home_routes.dart';
import 'package:paperless_satchel/features/login/presentation/login_routes.dart';
import 'package:paperless_satchel/features/settings/presentation/settings_routes.dart';
import 'package:paperless_satchel/features/startup/presentation/startup_routes.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_routes.dart';

/// The navigator of the whole window.
final rootNavigatorProvider = Provider<GlobalKey<NavigatorState>>(
  (ref) => GlobalKey<NavigatorState>(),
);

/// The routes of all features.
final appRoutesProvider = Provider<List<RouteBase>>((ref) {
  final root = ref.watch(rootNavigatorProvider);
  return [
    ...startupRoutes,
    ...loginRoutes(root),
    homeRoute(
      documentsRoute([
        ...menuEntryRoutes,
        correspondentsRoute([correspondentDocumentsRoute]),
        tagsRoute([tagDocumentsRoute]),
        settingsRoute,
        addAccountRoute(root),
      ]),
    ),
  ];
});

/// Shows the pages that the [StartState] allows, and no others.
final appRouterProvider = Provider<GoRouter>((ref) {
  final navigator = ref.watch(rootNavigatorProvider);

  // A link that could not be shown yet.
  String? waiting;

  final router = GoRouter(
    navigatorKey: navigator,
    initialLocation: AppPaths.loading,
    routes: ref.watch(appRoutesProvider),
    redirect: (context, route) {
      final state = ref.read(startNotifierProvider);
      if (_allows(state, route.uri)) return null;
      if (state is! LoggedIn && !_isOwnPath(route.uri)) {
        waiting = '${route.uri}';
      }
      return _first(state);
    },
    onException: (context, route, router) =>
        router.go(_first(ref.read(startNotifierProvider))),
  );
  ref.onDispose(router.dispose);

  // The redirect alone would keep dialogs and pushed pages.
  ref.listen(startNotifierProvider, (_, state) {
    final link = waiting;
    if (state is LoggedIn) waiting = null;
    navigator.currentState?.popUntil((route) => route.settings is Page);
    router.go(state is LoggedIn && link != null ? link : _first(state));
  });
  return router;
});

/// Where [state] starts.
String _first(StartState state) => switch (state) {
  StartLoading() => AppPaths.loading,
  LoginNeeded() => AppPaths.login,
  StorageFailed() => AppPaths.storageError,
  LoggedIn(:final account) => AppPaths.home(account.id),
};

bool _allows(StartState state, Uri uri) {
  final first = _first(state);
  return uri.path == first || uri.path.startsWith('$first/');
}

/// Whether the app itself leads to [uri] while nobody is logged in.
bool _isOwnPath(Uri uri) => const {
  '/',
  AppPaths.loading,
  AppPaths.login,
  AppPaths.storageError,
}.contains(uri.path);
