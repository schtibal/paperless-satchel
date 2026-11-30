import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/document_info.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/paper.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The document viewer.
class DocumentPage extends ConsumerStatefulWidget {
  const DocumentPage({
    required this.accountId,
    required this.documentId,
    super.key,
  });

  final String accountId;
  final int documentId;

  @override
  ConsumerState<DocumentPage> createState() => _DocumentPageState();
}

class _DocumentPageState extends ConsumerState<DocumentPage> {
  static const _toolbarHeight = 48.0;
  static const _infoWidth = 320.0;

  /// Whether info is shown, if there is room for it beside the document.
  bool _infoBeside = false;

  @override
  Widget build(BuildContext context) {
    final document = ref
        .watch(documentsProvider(widget.accountId))
        .value
        ?.items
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
                Expanded(child: _content(context, room: room)),
                if (beside)
                  SizedBox(
                    width: _infoWidth,
                    child: Material(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      child: DocumentInfo(document: document),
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
            onPressed: () => context.go(AppPaths.home(widget.accountId)),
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

  Widget _content(BuildContext context, {required bool room}) {
    return DocumentsState(
      accountId: widget.accountId,
      builder: (context, documents) {
        final l10n = AppLocalizations.of(context);
        if (!documents.any((document) => document.id == widget.documentId)) {
          return DocumentsMessage(text: l10n.documentNotFound);
        }
        return SingleChildScrollView(
          padding: EdgeInsets.all(room ? 16 : 0)
              .copyWith(bottom: 16 + MediaQuery.paddingOf(context).bottom),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Paper(
                key: const ValueKey('paper'),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Center(
                    child: Text(
                      l10n.documentPlaceholder,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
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
      builder: (_) => DocumentInfo(document: document),
    );
  }
}
