import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Shows the documents of an account with [builder], or why there are none yet.
class DocumentsState extends ConsumerWidget {
  const DocumentsState({
    required this.accountId,
    required this.builder,
    super.key,
  });

  final String accountId;
  final Widget Function(BuildContext context, List<DocumentSummary> documents)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = documentsProvider(accountId);
    final state = ref.watch(provider);

    if (state.isLoading) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.loading),
      );
    }
    if (state.error case final error?) {
      return DocumentsMessage(
        text: switch (error) {
          NoConnectionException() ||
          RequestTimeoutException() => l10n.documentsErrorConnection,
          _ => l10n.documentsErrorOther,
        },
        onRetry: () => ref.invalidate(provider),
      );
    }
    return builder(context, state.requireValue.items);
  }
}

/// A text in place of documents.
class DocumentsMessage extends StatelessWidget {
  const DocumentsMessage({required this.text, this.onRetry, super.key});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Semantics(
              liveRegion: true,
              child: Text(text, textAlign: TextAlign.center),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              FilledButton(
                onPressed: onRetry,
                child: Text(AppLocalizations.of(context).retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
