import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Says which documents are shown, if not all.
class FilterLine extends ConsumerWidget {
  const FilterLine({required this.query, required this.onRemove, super.key});

  final DocumentsQuery query;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final texts = [
      if (query.tagId case final id?) _tag(l10n, ref, id),
      if (query.correspondentId case final id?) _correspondent(l10n, ref, id),
      if (query.text case final text?) l10n.filteredByText(text),
    ];

    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Material(
        color: colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 16, end: 4),
          child: Row(
            children: [
              Icon(
                Icons.filter_alt_outlined,
                color: colors.onSecondaryContainer,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final text in texts)
                      Text(
                        text,
                        style: TextStyle(color: colors.onSecondaryContainer),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                color: colors.onSecondaryContainer,
                tooltip: l10n.removeFilter,
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _tag(AppLocalizations l10n, WidgetRef ref, int id) {
    final key = (accountId: query.accountId, tagId: id);
    return switch (ref.watch(tagNameProvider(key)).value) {
      final name? => l10n.filteredByTag(name),
      null => l10n.filteredByUnknownTag,
    };
  }

  String _correspondent(AppLocalizations l10n, WidgetRef ref, int id) {
    final key = (accountId: query.accountId, correspondentId: id);
    return switch (ref.watch(correspondentNameProvider(key)).value) {
      final name? => l10n.filteredByCorrespondent(name),
      null => l10n.filteredByUnknownCorrespondent,
    };
  }
}
