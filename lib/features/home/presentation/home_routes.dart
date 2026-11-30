import 'package:flutter/foundation.dart';

import 'package:go_router/go_router.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';

/// Home, with the other pages of an account below it.
GoRoute homeRoute(List<RouteBase> accountRoutes) => GoRoute(
  path: AppPaths.accountPattern,
  // Nothing of one account's page is kept for another.
  builder: (_, state) =>
      HomePage(key: ValueKey('home-${state.pathParameters[AppPaths.account]}')),
  routes: accountRoutes,
);
