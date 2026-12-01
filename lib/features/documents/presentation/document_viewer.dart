import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/document_file_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_view.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The pages of a document, or why there are none yet.
class DocumentViewer extends ConsumerStatefulWidget {
  const DocumentViewer({
    required this.accountId,
    required this.document,
    required this.initialPage,
    required this.onPage,
    super.key,
  });

  final String accountId;
  final DocumentSummary document;

  /// Counted from 1.
  final int initialPage;

  final ValueChanged<int> onPage;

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

    return DocumentsMessage(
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
          onPage: (page, count) {
            if (!mounted) return;
            setState(() => _shown = (page: page, count: count, name: name));
            _page = page;
            widget.onPage(page);
          },
          problem: (_, problem) => switch (problem) {
            PdfProblem.damaged => DocumentsMessage(
              text: l10n.documentDamaged,
              onRetry: () => unawaited(_downloadAgain()),
            ),
            PdfProblem.password => DocumentsMessage(
              text: l10n.documentProtected,
            ),
          },
        ),
        if (shown != null && shown.name == name)
          Align(
            alignment: Alignment.bottomCenter,
            child: _PageNumber(page: shown.page, count: shown.count),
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
  const _PageNumber({required this.page, required this.count});

  final int page;
  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: theme.colorScheme.inverseSurface,
            shape: const StadiumBorder(),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              l10n.documentPage(page, count),
              semanticsLabel: l10n.documentPageLabel(page, count),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onInverseSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
