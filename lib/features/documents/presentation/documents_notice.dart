import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/list_notice.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

/// The documents of [query] in [child], and below it why they may not be those
/// of the server.
class DocumentsWithNotice extends ConsumerWidget {
  const DocumentsWithNotice({
    required this.query,
    required this.list,
    required this.child,
    super.key,
  });

  final DocumentsQuery query;
  final DocumentsList list;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = _notice(AppLocalizations.of(context), list);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeBottom: notice != null,
              child: child,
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
                    .read(documentsNotifierProvider(query).notifier)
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
}
