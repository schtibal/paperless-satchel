import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// The details of a document.
class DocumentInfo extends StatelessWidget {
  const DocumentInfo({required this.document, super.key});

  final DocumentSummary document;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final created = MaterialLocalizations.of(context)
        .formatShortDate(document.created);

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
          _Detail(label: l10n.documentTitleLabel, value: document.title),
          _Detail(label: l10n.documentCreatedLabel, value: created),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});

  final String label;
  final String value;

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
            Text(value, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
