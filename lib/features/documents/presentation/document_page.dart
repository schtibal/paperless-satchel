import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/documents/presentation/document_navigation.dart';
import 'package:paperless_satchel/features/documents/presentation/document_search_bar.dart';
import 'package:paperless_satchel/features/documents/presentation/outline_sheet.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';
import 'package:paperless_satchel/features/documents/presentation/document_viewer.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/page_message.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The document viewer.
class DocumentPage extends ConsumerStatefulWidget {
  const DocumentPage({
    required this.accountId,
    required this.documentId,
    this.address,
    this.found,
    super.key,
  });

  final String accountId;
  final int documentId;

  /// The list below it. By default, that of all documents.
  final DocumentsAddress? address;

  /// What a search was for that found it, if it is not from that list.
  final String? found;

  DocumentsAddress get _address =>
      address ?? DocumentsAddress(DocumentsQuery(accountId));

  /// The documents that it is one of.
  DocumentsQuery get _query => switch (found) {
    final text? => DocumentsQuery(accountId, text: text),
    null => _address.query,
  };

  @override
  ConsumerState<DocumentPage> createState() => _DocumentPageState();
}

class _DocumentPageState extends ConsumerState<DocumentPage> {
  final _navigation = DocumentNavigation(PdfHandle());
  final _searchText = TextEditingController();
  final _searchFocus = FocusNode();

  /// Whether the search bar is shown.
  bool _searching = false;

  /// The outline of the PDF, once it is shown. Empty if it has none.
  List<PdfOutlineEntry> _outline = const [];
  bool _outlineAsked = false;

  @override
  void initState() {
    super.initState();
    _navigation.addListener(_askOutline);
  }

  @override
  void dispose() {
    _navigation.dispose();
    _searchText.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Once the PDF is shown.
  Future<void> _askOutline() async {
    if (_outlineAsked || _navigation.count == 0) return;
    _outlineAsked = true;
    final outline = await _navigation.handle.outline();
    if (mounted) setState(() => _outline = outline);
  }

  void _openSearch() {
    setState(() => _searching = true);
    // The page has the focus when it opens, which would keep it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    _navigation.handle.endSearch();
    _searchText.clear();
    setState(() => _searching = false);
  }

  static const _toolbarHeight = 48.0;
  static const _infoWidth = 320.0;

  /// Whether info is shown, if there is room for it beside the document.
  bool _infoBeside = false;

  /// The page that the user is on, also when the document is loaded again.
  int _page = 1;

  DocumentsQuery get _query => widget._query;

  @override
  Widget build(BuildContext context) {
    final document = ref
        .watch(documentsNotifierProvider(_query))
        .value
        ?.documents
        .where((document) => document.id == widget.documentId)
        .firstOrNull;

    return LayoutBuilder(
      builder: (context, constraints) {
        final room = constraints.maxWidth >= wideWidth;
        final beside = room && _infoBeside && document != null;

        return PopScope(
          canPop: !beside && !_searching,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_searching) {
              _closeSearch();
            } else {
              setState(() => _infoBeside = false);
            }
          },
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyF, control: true):
                  _openSearch,
              if (_searching) ...{
                const SingleActivator(LogicalKeyboardKey.escape): _closeSearch,
                const SingleActivator(LogicalKeyboardKey.f3):
                    _navigation.handle.nextMatch,
                const SingleActivator(LogicalKeyboardKey.f3, shift: true):
                    _navigation.handle.previousMatch,
              },
            },
            // Keys reach the shortcut also when nothing else has the focus.
            child: Focus(
              autofocus: true,
              child: Scaffold(
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest,
                appBar: _toolbar(context, document, room: room, beside: beside),
                body: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _content()),
                    if (beside)
                      SizedBox(
                        width: _infoWidth,
                        child: Material(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerLow,
                          child: DocumentInfo(
                            accountId: widget.accountId,
                            document: document,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  AppBar _toolbar(
    BuildContext context,
    DocumentSummary? document, {
    required bool room,
    required bool beside,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final menuHidden = isMenuPanelHidden(context, ref);

    return AppBar(
      toolbarHeight: _toolbarHeight,
      backgroundColor: theme.colorScheme.surfaceContainer,
      scrolledUnderElevation: 0,
      leadingWidth: menuHidden ? 2 * _toolbarHeight : _toolbarHeight,
      leading: Row(
        children: [
          if (menuHidden) const ShowMenuButton(),
          IconButton(
            icon: const Icon(Icons.close),
            tooltip: l10n.closeDocument,
            // Not a pop, which would only close info.
            onPressed: () => context.go(widget._address.path),
          ),
        ],
      ),
      titleSpacing: 8,
      title: Text(
        document?.title ?? l10n.documentTitle,
        style: theme.textTheme.titleMedium,
      ),
      bottom: _searching
          ? DocumentSearchBar(
              navigation: _navigation,
              controller: _searchText,
              focus: _searchFocus,
              onClose: _closeSearch,
            )
          : null,
      actions: [
        if (document != null && !_searching)
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: l10n.documentSearch,
            onPressed: _openSearch,
          ),
        if (_outline.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.toc),
            tooltip: l10n.documentOutline,
            onPressed: () =>
                unawaited(showOutline(context, _outline, _navigation)),
          ),
        if (document != null)
          IconButton(
            icon: const Icon(Icons.info_outline),
            selectedIcon: const Icon(Icons.info),
            isSelected: beside,
            tooltip: l10n.documentInfo,
            onPressed: () => room
                ? setState(() => _infoBeside = !_infoBeside)
                : _showSheet(context, document),
          ),
      ],
    );
  }

  Widget _content() {
    return DocumentsState(
      query: _query,
      builder: (context, list) {
        final document = list.documents
            .where((document) => document.id == widget.documentId)
            .firstOrNull;
        if (document == null) {
          return PageMessage(
            text: AppLocalizations.of(context).documentNotFound,
          );
        }
        return SafeArea(
          top: false,
          child: DocumentViewer(
            accountId: widget.accountId,
            document: document,
            initialPage: _page,
            // Nothing here shows it.
            onPage: (page) => _page = page,
            navigation: _navigation,
          ),
        );
      },
    );
  }

  void _showSheet(BuildContext context, DocumentSummary document) {
    showModalBottomSheet<void>(
      context: context,
      // The router closes what is there when the account changes.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          DocumentInfo(accountId: widget.accountId, document: document),
    );
  }
}
