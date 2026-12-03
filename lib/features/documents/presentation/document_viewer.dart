import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/document_file_provider.dart';
import 'package:paperless_satchel/features/documents/domain/link_address.dart';
import 'package:paperless_satchel/features/documents/presentation/document_navigation.dart';
import 'package:paperless_satchel/features/documents/presentation/go_to_page.dart';
import 'package:paperless_satchel/features/documents/presentation/link_dialog.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_view.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/page_message.dart';

/// The pages of a document, or why there are none yet.
class DocumentViewer extends ConsumerStatefulWidget {
  const DocumentViewer({
    required this.accountId,
    required this.document,
    required this.initialPage,
    required this.onPage,
    required this.navigation,
    super.key,
  });

  final String accountId;
  final DocumentSummary document;

  /// Counted from 1.
  final int initialPage;

  final ValueChanged<int> onPage;

  /// Where the reader is, and the PDF widget's handle.
  final DocumentNavigation navigation;

  @override
  ConsumerState<DocumentViewer> createState() => _DocumentViewerState();
}

class _DocumentViewerState extends ConsumerState<DocumentViewer> {
  late int _page = widget.initialPage;

  /// The page that is shown, how many there are, and of which file.
  ({int page, int count, String name})? _shown;

  DocumentKey get _key => (
    accountId: widget.accountId,
    documentId: widget.document.id,
    modified: widget.document.modified,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(documentFileProvider(_key));

    if (state.isLoading) return _progress(l10n, const DocumentDownloading());
    if (state.error case final error?) return _error(l10n, error);
    return switch (state.requireValue) {
      final DocumentDownloading state => _progress(l10n, state),
      final DocumentReady state => _pages(l10n, state),
    };
  }

  Widget _progress(AppLocalizations l10n, DocumentDownloading state) {
    final total = state.total;

    return Center(
      child: CircularProgressIndicator(
        value: total == null || total <= 0
            ? null
            : min(1, state.received / total),
        semanticsLabel: l10n.loading,
      ),
    );
  }

  Widget _error(AppLocalizations l10n, Object error) {
    final (text, canRetry) = switch (error) {
      WrongFileTypeException() => (l10n.documentTypeNotShown, false),
      NoPermissionException() => (l10n.documentNoPermission, false),
      NotFoundException() => (l10n.documentNotFound, false),
      NoConnectionException() ||
      RequestTimeoutException() => (l10n.documentsErrorConnection, true),
      _ => (l10n.documentErrorOther, true),
    };

    return PageMessage(
      text: text,
      onRetry: canRetry
          ? () => ref.invalidate(documentFileProvider(_key))
          : null,
    );
  }

  Widget _pages(AppLocalizations l10n, DocumentReady state) {
    final name = state.name;
    final shown = _shown;

    return Stack(
      fit: StackFit.expand,
      children: [
        ref.watch(pdfViewProvider)(
          // Another file starts anew, on the same page.
          key: ValueKey(name),
          name: name,
          bytes: state.bytes,
          initialPage: _page,
          handle: widget.navigation.handle,
          onLink: (target) => switch (target) {
            PageTarget(:final page) => widget.navigation.jumpTo(page),
            AddressTarget(:final address) => unawaited(
              openLink(context, ref, address),
            ),
          },
          onPage: (page, count) {
            if (!mounted) return;
            widget.navigation.shown(page, count);
            setState(() => _shown = (page: page, count: count, name: name));
            _page = page;
            widget.onPage(page);
          },
          problem: (_, problem) {
            // No page number over the message.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _shown != null) setState(() => _shown = null);
            });
            return switch (problem) {
              PdfProblem.damaged => PageMessage(
                text: l10n.documentDamaged,
                onRetry: () => unawaited(_downloadAgain()),
              ),
              PdfProblem.password => PageMessage(text: l10n.documentProtected),
            };
          },
        ),
        if (shown != null && shown.name == name)
          Align(
            alignment: Alignment.bottomCenter,
            child: _PageNumber(
              page: shown.page,
              count: shown.count,
              onTap: () => unawaited(askForPage(context, widget.navigation)),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.bottomStart,
          child: ListenableBuilder(
            listenable: widget.navigation,
            builder: (context, _) => switch (widget.navigation.returnPage) {
              final page? => Padding(
                // Above the page number, which is at the bottom too.
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 76),
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.undo),
                  label: Text(l10n.documentBackToPage(page)),
                  onPressed: widget.navigation.goBack,
                ),
              ),
              null => const SizedBox.shrink(),
            },
          ),
        ),
      ],
    );
  }

  Future<void> _downloadAgain() async {
    final key = _key;
    try {
      final repository = await ref.read(
        documentFilesRepositoryProvider(key.accountId).future,
      );
      await repository.discard(key.documentId);
    } on Exception {
      // Logged out meanwhile, or the manifest fails. Then the file is as before.
    }
    if (mounted) {
      setState(() => _shown = null);
      ref.invalidate(documentFileProvider(key));
    }
  }
}

/// Where the user is in the document.
class _PageNumber extends StatelessWidget {
  const _PageNumber({
    required this.page,
    required this.count,
    required this.onTap,
  });

  final int page;
  final int count;

  /// Asks for a page to go to.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Semantics(
        container: true,
        button: true,
        label: l10n.documentPageButton(page, count),
        excludeSemantics: true,
        child: Material(
          color: theme.colorScheme.inverseSurface,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              // Large enough to touch.
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    l10n.documentPage(page, count),
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onInverseSurface,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
