import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_paths.dart';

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
  routes: [_documentRoute(), ...otherRoutes],
);

/// The browser with the documents of one correspondent, and the viewer below it.
/// Below the list of correspondents.
final correspondentDocumentsRoute = GoRoute(
  path: ':${AppPaths.correspondentId}',
  redirect: (_, state) => _correspondentId(state) == null
      ? AppPaths.menuEntry(
          state.pathParameters[AppPaths.account]!,
          AppPaths.correspondents,
        )
      : null,
  pageBuilder: (context, state) {
    final query = _query(state);
    return _page(
      context,
      state,
      DocumentsPage(
        key: ValueKey('documents-${query.accountId}-${query.correspondentId}'),
        accountId: query.accountId,
        correspondentId: query.correspondentId,
      ),
    );
  },
  routes: [_documentRoute()],
);

GoRoute _documentRoute() => GoRoute(
  path: AppPaths.documentPattern,
  redirect: (_, state) =>
      _documentId(state) == null ? _query(state).path : null,
  pageBuilder: (context, state) {
    final query = _query(state);
    final documentId = _documentId(state)!;
    return _page(
      context,
      state,
      DocumentPage(
        key: ValueKey('document-${query.accountId}-$documentId'),
        accountId: query.accountId,
        documentId: documentId,
        correspondentId: query.correspondentId,
      ),
    );
  },
);

Page<void> _page(BuildContext context, GoRouterState state, Widget child) =>
    MediaQuery.disableAnimationsOf(context)
    ? NoTransitionPage<void>(key: state.pageKey, child: child)
    : MaterialPage<void>(key: state.pageKey, child: child);

/// The documents that a page belongs to.
DocumentsQuery _query(GoRouterState state) => DocumentsQuery(
  state.pathParameters[AppPaths.account]!,
  correspondentId: _correspondentId(state),
);

int? _correspondentId(GoRouterState state) =>
    int.tryParse(state.pathParameters[AppPaths.correspondentId] ?? '');

int? _documentId(GoRouterState state) =>
    int.tryParse(state.pathParameters[AppPaths.documentId]!);
