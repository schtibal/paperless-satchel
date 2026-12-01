import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// What comes after the documents that have been fetched: an indicator, or why
/// there are no more yet.
class DocumentsFooter extends StatelessWidget {
  const DocumentsFooter({required this.list, required this.onRetry, super.key});

  static const _height = 72.0;

  final DocumentsList list;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (!list.hasMore) return const SliverToBoxAdapter();

    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _height),
      child: switch (list.error) {
        final error? => _failure(context, error),
        null when list.loadingMore => _indicator(context),
        null => null,
      },
    );
    return SliverLayoutBuilder(
      builder: (_, constraints) => SliverToBoxAdapter(
        // It is there all the time, and must not move when it cannot be seen.
        child: TickerMode(
          enabled: constraints.remainingPaintExtent > 0,
          child: content,
        ),
      ),
    );
  }

  Widget _indicator(BuildContext context) => Center(
    heightFactor: 1,
    child: CircularProgressIndicator(
      semanticsLabel: AppLocalizations.of(context).loadingMore,
    ),
  );

  Widget _failure(BuildContext context, Object error) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        spacing: 4,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(switch (error) {
              NoConnectionException() ||
              RequestTimeoutException() => l10n.documentsErrorConnection,
              _ => l10n.moreDocumentsError,
            }, textAlign: TextAlign.center),
          ),
          TextButton(onPressed: onRetry, child: Text(l10n.retry)),
        ],
      ),
    );
  }
}
