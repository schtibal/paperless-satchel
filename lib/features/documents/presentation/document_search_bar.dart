import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/presentation/document_navigation.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The search in a document, below its toolbar.
class DocumentSearchBar extends StatelessWidget implements PreferredSizeWidget {
  const DocumentSearchBar({
    required this.navigation,
    required this.controller,
    required this.focus,
    required this.onClose,
    super.key,
  });

  final DocumentNavigation navigation;

  /// Kept by the page, so that the text stays when the device turns.
  final TextEditingController controller;
  final FocusNode focus;

  final VoidCallback onClose;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  PdfHandle get _handle => navigation.handle;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
        const SingleActivator(LogicalKeyboardKey.f3): _handle.nextMatch,
        const SingleActivator(LogicalKeyboardKey.f3, shift: true):
            _handle.previousMatch,
        const SingleActivator(LogicalKeyboardKey.enter, shift: true):
            _handle.previousMatch,
      },
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(8, 0, 4, 4),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: TextField(
                controller: controller,
                focusNode: focus,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.documentSearch,
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (text) =>
                    _handle.search(text, fromPage: navigation.page),
                onSubmitted: (_) => _handle.nextMatch(),
                // Keeps the focus, so that Enter goes on to the next.
                onEditingComplete: () {},
              ),
            ),
            Flexible(
              flex: 2,
              child: ListenableBuilder(
                listenable: _handle,
                builder: (context, _) => _Status(
                  state: _handle.searchState,
                  hasText: controller.text.trim().isNotEmpty,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _handle,
              builder: (context, _) {
                final found = _handle.searchState.count > 0;
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_up),
                      tooltip: l10n.documentSearchPrevious,
                      onPressed: found ? _handle.previousMatch : null,
                    ),
                    IconButton(
                      icon: const Icon(Icons.keyboard_arrow_down),
                      tooltip: l10n.documentSearchNext,
                      onPressed: found ? _handle.nextMatch : null,
                    ),
                  ],
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: l10n.documentSearchClose,
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}

/// How far the search is, and what it found.
class _Status extends StatelessWidget {
  const _Status({required this.state, required this.hasText});

  final PdfSearchState state;
  final bool hasText;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    if (!state.active || !hasText) return const SizedBox.shrink();

    final current = (state.current ?? 0) + 1;
    final text = switch (state) {
      PdfSearchState(noText: true) => l10n.documentSearchNoText,
      PdfSearchState(count: 0, searching: false) => l10n.documentSearchNone,
      PdfSearchState(count: 0) => null,
      PdfSearchState(limitReached: true, :final count) =>
        l10n.documentSearchCountMore(current, count),
      PdfSearchState(:final count) => l10n.documentSearchCount(current, count),
    };

    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (state.searching)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  value: state.progress,
                  semanticsLabel: l10n.documentSearching,
                ),
              ),
            ),
          if (text != null)
            Flexible(
              child: Text(
                text,
                style: theme.textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }
}
