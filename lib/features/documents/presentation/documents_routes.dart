import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/documents/presentation/view_page.dart';

/// Reads where a list is. Null if the address is not one.
typedef _ReadAddress = DocumentsAddress? Function(GoRouterState state);

/// The browser, which is the first page of an account, with the viewer, the
/// browser with a filter, and the [otherRoutes] of the account below it.
GoRoute documentsRoute(List<RouteBase> otherRoutes) => GoRoute(
  path: AppPaths.accountPattern,
  builder: (_, state) => _documentsPage(_all(state)),
  routes: [
    _documentRoute(_all),
    _listRoute(AppPaths.matching, _matching),
    _listRoute('${AppPaths.views}/:${AppPaths.viewId}', _ofView),
    ...otherRoutes,
  ],
);

/// The browser with the documents of one correspondent, and the viewer below it.
/// Below the list of correspondents.
final correspondentDocumentsRoute = _listRoute(
  ':${AppPaths.correspondentId}',
  _ofCorrespondent,
);

/// The same for one tag. Below the page of tags.
final tagDocumentsRoute = _listRoute(':${AppPaths.tagId}', _withTag);

/// The browser with a filter, and the viewer below it.
GoRoute _listRoute(String path, _ReadAddress address) => GoRoute(
  path: path,
  // To the page below it.
  redirect: (_, state) {
    if (address(state) != null) return null;
    final segments = state.matchedLocation.split('/')..removeLast();
    return segments.join('/');
  },
  pageBuilder: (context, state) =>
      _page(context, state, _documentsPage(address(state)!)),
  routes: [_documentRoute(address)],
);

/// The dashboard, which [page] builds, with the viewer of the documents of its
/// views below it. Beside the account's other pages, so that Back on it leaves
/// the app.
GoRoute dashboardRoute(Widget Function(String accountId) page) => GoRoute(
  path: '${AppPaths.accountPattern}/${AppPaths.dashboard}',
  pageBuilder: (context, state) => NoTransitionPage<void>(
    key: state.pageKey,
    child: page(_accountId(state)),
  ),
  routes: [
    _documentRoute(
      _ofDashboardView,
      path: '${AppPaths.views}/:${AppPaths.viewId}/${AppPaths.documentPattern}',
    ),
  ],
);

GoRoute _documentRoute(
  _ReadAddress address, {
  String path = AppPaths.documentPattern,
}) => GoRoute(
  path: path,
  // The route of the list comes first, and makes sure that there is one.
  redirect: (_, state) =>
      _documentId(state) == null ? address(state)?.path : null,
  pageBuilder: (context, state) {
    final list = address(state)!;
    final documentId = _documentId(state)!;
    return _page(
      context,
      state,
      DocumentPage(
        key: ValueKey('document-${list.query.accountId}-$documentId'),
        accountId: list.query.accountId,
        documentId: documentId,
        address: list,
        found: DocumentsAddress.foundIn(state.uri),
      ),
    );
  },
);

Widget _documentsPage(DocumentsAddress address) => switch (address.query) {
  DocumentsQuery(:final accountId, :final viewId?) => ViewPage(
    // Another view keeps nothing of this one.
    key: ValueKey(address),
    accountId: accountId,
    viewId: viewId,
  ),
  _ => _browserPage(address),
};

DocumentsPage _browserPage(DocumentsAddress address) => DocumentsPage(
  // With another filter, nothing is kept.
  key: ValueKey(address),
  accountId: address.query.accountId,
  correspondentId: address.query.correspondentId,
  tagId: address.query.tagId,
  text: address.query.text,
  from: address.from,
);

Page<void> _page(BuildContext context, GoRouterState state, Widget child) =>
    MediaQuery.disableAnimationsOf(context)
    ? NoTransitionPage<void>(key: state.pageKey, child: child)
    : MaterialPage<void>(key: state.pageKey, child: child);

String _accountId(GoRouterState state) =>
    state.pathParameters[AppPaths.account]!;

DocumentsAddress _all(GoRouterState state) =>
    DocumentsAddress(DocumentsQuery(_accountId(state)));

DocumentsAddress? _matching(GoRouterState state) =>
    DocumentsAddress.matching(_accountId(state), state.uri.queryParameters);

DocumentsAddress? _ofCorrespondent(GoRouterState state) {
  final id = int.tryParse(state.pathParameters[AppPaths.correspondentId]!);
  if (id == null) return null;
  return DocumentsAddress(
    DocumentsQuery(_accountId(state), correspondentId: id),
    from: OpenedFrom.correspondents,
  );
}

DocumentsAddress? _withTag(GoRouterState state) {
  final id = int.tryParse(state.pathParameters[AppPaths.tagId]!);
  if (id == null) return null;
  return DocumentsAddress(
    DocumentsQuery(_accountId(state), tagId: id),
    from: OpenedFrom.tags,
  );
}

DocumentsAddress? _ofDashboardView(GoRouterState state) {
  final id = int.tryParse(state.pathParameters[AppPaths.viewId]!);
  if (id == null) return null;
  return DocumentsAddress(
    DocumentsQuery(_accountId(state), viewId: id),
    from: OpenedFrom.dashboard,
  );
}

DocumentsAddress? _ofView(GoRouterState state) {
  final id = int.tryParse(state.pathParameters[AppPaths.viewId]!);
  if (id == null) return null;
  return DocumentsAddress(DocumentsQuery(_accountId(state), viewId: id));
}

int? _documentId(GoRouterState state) =>
    int.tryParse(state.pathParameters[AppPaths.documentId]!);
