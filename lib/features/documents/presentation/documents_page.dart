import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_refresher.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_button.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/filter_line.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/search/domain/matching.dart';
import 'package:paperless_satchel/features/search/presentation/search_box.dart';
import 'package:paperless_satchel/features/search/presentation/search_results.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/list_notice.dart';
import 'package:paperless_satchel/shared/page_message.dart';
import 'package:paperless_satchel/shared/reconnect.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// From this width on, there is room for a title beside all buttons.
const _titleWidth = 360.0;

/// The document browser, with the search above it.
class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({
    required this.accountId,
    this.correspondentId,
    this.tagId,
    this.text,
    this.from = OpenedFrom.documents,
    super.key,
  });

  final String accountId;

  /// Only documents of this correspondent.
  final int? correspondentId;

  /// Only documents with this tag.
  final int? tagId;

  /// Only documents with this in their title or content.
  final String? text;

  final OpenedFrom from;

  DocumentsAddress get _address => DocumentsAddress(
    DocumentsQuery(
      accountId,
      correspondentId: correspondentId,
      tagId: tagId,
      text: text,
    ),
    from: from,
  );

  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  final _scrolling = DocumentsScrollController();

  final _input = TextEditingController();
  final _inputFocus = FocusNode();

  /// Whether the user is in the search, with results or without.
  bool _searching = false;

  final _collapsed = <SearchKind>{};

  DocumentsAddress get _address => widget._address;

  DocumentsQuery get _query => _address.query;

  @override
  void initState() {
    super.initState();
    _input.addListener(() => setState(() {}));
    _inputFocus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _scrolling.dispose();
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (_inputFocus.hasFocus && !_searching) setState(() => _searching = true);
  }

  void _openSearch() {
    setState(() => _searching = true);
    _inputFocus.requestFocus();
  }

  void _closeSearch() {
    _input.clear();
    _inputFocus.unfocus();
    setState(() => _searching = false);
  }

  /// Shows other documents, or those that are here already.
  void _show(DocumentsQuery query, {bool closeSearch = true}) {
    // Back must not bring the keyboard.
    _inputFocus.unfocus();
    if (closeSearch || query == _query) _closeSearch();
    if (query != _query) context.go(DocumentsAddress(query).path);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = _view();
    final found = _searching ? searchText(_input.text) : null;
    if (_searching) keepSearchLists(ref, widget.accountId);

    return DocumentsRefresher(query: _query, child: _page(l10n, view, found));
  }

  Widget _page(AppLocalizations l10n, DocumentsView? view, String? found) {
    return PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeSearch();
      },
      child: CallbackShortcuts(
        bindings: {
          if (_searching)
            const SingleActivator(LogicalKeyboardKey.escape): _closeSearch,
        },
        // Around the scaffold, which scrolls it when the status bar of iOS is
        // tapped.
        child: PrimaryScrollController(
          controller: _scrolling,
          child: LayoutBuilder(
            builder: (context, constraints) => Scaffold(
              appBar: _bar(l10n, view, constraints.maxWidth),
              body: Stack(
                fit: StackFit.expand,
                children: [
                  // Stays as it is below the results.
                  Offstage(
                    offstage: found != null,
                    child: ExcludeFocus(
                      excluding: found != null,
                      child: _documents(l10n, view),
                    ),
                  ),
                  if (found != null) _results(found),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The search box is always there if [width] has room for it.
  AppBar _bar(AppLocalizations l10n, DocumentsView? view, double width) {
    final room = width >= wideWidth;
    final box = SearchBox(controller: _input, focus: _inputFocus);
    if (_searching && !room) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: l10n.closeSearch,
          onPressed: _closeSearch,
        ),
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsetsDirectional.only(end: 16),
          child: box,
        ),
      );
    }

    final menuHidden = isMenuPanelHidden(context, ref);
    final parent = _address.parent;
    // The line below says what is shown.
    final titled = parent == null || width >= _titleWidth;
    final title = Text(l10n.menuDocuments);
    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: menuHidden && parent != null ? 96 : null,
      leading: parent == null
          ? (menuHidden ? const ShowMenuButton() : null)
          : Row(
              children: [
                if (menuHidden) const ShowMenuButton(),
                BackButton(onPressed: () => context.go(parent)),
              ],
            ),
      title: room
          ? Row(
              spacing: 16,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Semantics(container: true, child: title)),
                Flexible(
                  flex: 2,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: box,
                  ),
                ),
              ],
            )
          : (titled ? title : null),
      actions: [
        if (!room)
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: l10n.search,
            onPressed: _openSearch,
          ),
        if (view != null) DocumentsViewButton(view: view, onSelected: _choose),
        const AccountMenuButton(),
      ],
    );
  }

  Widget _documents(AppLocalizations l10n, DocumentsView? view) {
    // In every view, so that changing it fetches nothing.
    final names = DocumentNames(
      correspondents:
          ref.watch(correspondentNamesProvider(_query)).value ?? const {},
      tags: ref.watch(documentTagsProvider(_query)).value ?? const {},
    );

    return Column(
      children: [
        if (_query.isFiltered)
          FilterLine(
            query: _query,
            onRemove: () => context.go(AppPaths.home(widget.accountId)),
          ),
        Expanded(
          child: view == null
              ? Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: l10n.loading,
                  ),
                )
              : DocumentsState(
                  query: _query,
                  builder: (context, list) => list.documents.isEmpty
                      ? PageMessage(
                          text: _query.text == null
                              ? l10n.noDocuments
                              : l10n.noDocumentsMatch,
                        )
                      : _withNotice(l10n, list, names, view),
                ),
        ),
      ],
    );
  }

  /// The browser, and below it why the documents may not be those of the
  /// server.
  Widget _withNotice(
    AppLocalizations l10n,
    DocumentsList list,
    DocumentNames names,
    DocumentsView view,
  ) {
    final notice = _notice(l10n, list);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: notice != null,
              child: _browser(list, names, view),
            ),
          ),
          if (notice != null)
            ConstrainedBox(
              // Leaves something of the list, when text is large.
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight * 0.4,
              ),
              child: ListNotice(
                text: notice,
                onRetry: () => ref
                    .read(documentsNotifierProvider(_query).notifier)
                    .refresh(),
              ),
            ),
        ],
      ),
    );
  }

  /// Why the documents shown may not be those of the server.
  static String? _notice(AppLocalizations l10n, DocumentsList list) =>
      switch (list.refreshError) {
        null => null,
        final error when isConnectionError(error) => l10n.documentsOffline,
        _ => l10n.documentsNotUpdated,
      };

  Widget _browser(
    DocumentsList list,
    DocumentNames names,
    DocumentsView view,
  ) => DocumentsBrowser(
    accountId: widget.accountId,
    list: list,
    names: names,
    view: view,
    controller: _scrolling,
    onOpen: (document) => context.go(_address.document(document.id)),
    onMore: () =>
        ref.read(documentsNotifierProvider(_query).notifier).fetchMore(),
    onRetry: () =>
        ref.read(documentsNotifierProvider(_query).notifier).retryMore(),
    onRefresh: () =>
        ref.read(documentsNotifierProvider(_query).notifier).refresh(),
  );

  Widget _results(String text) => SearchResults(
    accountId: widget.accountId,
    text: text,
    collapsed: _collapsed,
    onToggle: (kind) => setState(() {
      if (!_collapsed.remove(kind)) _collapsed.add(kind);
    }),
    onDocument: (document) {
      _inputFocus.unfocus();
      context.go(_address.document(document.id, found: text));
    },
    onAllDocuments: () =>
        _show(DocumentsQuery(widget.accountId, text: text), closeSearch: false),
    onTag: (id) => _show(DocumentsQuery(widget.accountId, tagId: id)),
    onCorrespondent: (id) =>
        _show(DocumentsQuery(widget.accountId, correspondentId: id)),
  );

  bool get _isLandscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  /// Null until it is known what the user has chosen.
  DocumentsView? _view() {
    final chosen = ref.watch(documentsViewNotifierProvider);
    if (chosen.isLoading) return null;
    return chosen.value?.of(landscape: _isLandscape) ??
        DocumentsView.standard(wide: isWide(context));
  }

  Future<void> _choose(DocumentsView view) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = AppLocalizations.of(context).settingNotSaved;
    try {
      await ref
          .read(documentsViewNotifierProvider.notifier)
          .choose(view, landscape: _isLandscape);
    } on Exception {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }
}
