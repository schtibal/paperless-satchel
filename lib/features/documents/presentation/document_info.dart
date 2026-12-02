import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The details of a document. Names come from the device first.
class DocumentInfo extends ConsumerWidget {
  const DocumentInfo({
    required this.accountId,
    required this.document,
    super.key,
  });

  final String accountId;
  final DocumentSummary document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final created = MaterialLocalizations.of(context)
        .formatShortDate(document.created);
    final correspondent = switch (document.correspondentId) {
      final id? =>
        ref
            .watch(
              correspondentNameProvider((
                accountId: accountId,
                correspondentId: id,
              )),
            )
            .value,
      null => null,
    };
    final type = switch (document.documentTypeId) {
      final id? =>
        ref
            .watch(
              documentTypeNameProvider((
                accountId: accountId,
                documentTypeId: id,
              )),
            )
            .value,
      null => null,
    };
    final tags = [
      for (final id in document.tagIds)
        ?ref.watch(tagNameProvider((accountId: accountId, tagId: id))).value,
    ]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        16,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.documentInfo,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          _Detail(label: l10n.documentTitleLabel, values: [document.title]),
          _Detail(label: l10n.documentCreatedLabel, values: [created]),
          if (correspondent != null)
            _Detail(
              label: l10n.documentCorrespondentLabel,
              values: [correspondent],
            ),
          if (type != null)
            _Detail(label: l10n.documentTypeLabel, values: [type]),
          if (tags.isNotEmpty)
            _Detail(label: l10n.documentTagsLabel, values: tags),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.values});

  final String label;

  /// Each on a line of its own.
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            for (final value in values)
              Text(value, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
