import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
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
          canPop: !beside,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) setState(() => _infoBeside = false);
          },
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
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      child: DocumentInfo(
                        accountId: widget.accountId,
                        document: document,
                      ),
                    ),
                  ),
              ],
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
      actions: [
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
