import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';

/// The browser, which is the first page of an account, with the viewer and the
/// [otherRoutes] of the account below it.
GoRoute documentsRoute(List<RouteBase> otherRoutes) => GoRoute(
  path: AppPaths.accountPattern,
  builder: (_, state) {
    final accountId = state.pathParameters[AppPaths.account]!;
    return DocumentsPage(
      key: ValueKey('documents-$accountId'),
      accountId: accountId,
    );
  },
  routes: [_documentRoute, ...otherRoutes],
);

final _documentRoute = GoRoute(
  path: AppPaths.documentPattern,
  redirect: (_, state) => _documentId(state) == null
      ? AppPaths.home(state.pathParameters[AppPaths.account]!)
      : null,
  pageBuilder: (context, state) {
    final accountId = state.pathParameters[AppPaths.account]!;
    final documentId = _documentId(state)!;
    final page = DocumentPage(
      key: ValueKey('document-$accountId-$documentId'),
      accountId: accountId,
      documentId: documentId,
    );
    return MediaQuery.disableAnimationsOf(context)
        ? NoTransitionPage<void>(key: state.pageKey, child: page)
        : MaterialPage<void>(key: state.pageKey, child: page);
  },
);

int? _documentId(GoRouterState state) =>
    int.tryParse(state.pathParameters[AppPaths.documentId]!);
