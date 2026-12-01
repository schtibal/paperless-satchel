import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/page_message.dart';

/// Shows the documents that a query asks for with [builder], or why there are none yet.
class DocumentsState extends ConsumerWidget {
  const DocumentsState({required this.query, required this.builder, super.key});

  final DocumentsQuery query;
  final Widget Function(BuildContext context, List<DocumentSummary> documents)
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final provider = documentsProvider(query);
    final state = ref.watch(provider);

    if (state.isLoading) {
      return Center(
        child: CircularProgressIndicator(semanticsLabel: l10n.loading),
      );
    }
    if (state.error case final error?) {
      return PageMessage(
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
