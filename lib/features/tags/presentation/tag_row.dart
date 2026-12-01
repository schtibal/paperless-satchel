import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/text_size.dart';

const _padding = EdgeInsetsDirectional.fromSTEB(16, 8, 4, 8);

/// A tag in the list.
class TagRow extends StatelessWidget {
  const TagRow({required this.tag, required this.onOpen, super.key});

  final DocumentTag tag;

  /// Shows the documents.
  final VoidCallback onOpen;

  /// The same for all rows.
  static double height(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return max(
      64,
      _padding.vertical +
          lineHeight(context, theme.titleMedium) +
          lineHeight(context, theme.bodyMedium),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Padding(
      padding: _padding,
      child: Row(
        children: [
          _ColorDot(tag.color),
          const SizedBox(width: 16),
          Expanded(
            child: MergeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tag.name,
                    style: theme.textTheme.titleMedium,
                    strutStyle: fixedLine(theme.textTheme.titleMedium),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (tag.documentCount case final count?)
                    Text(
                      l10n.documentCount(count),
                      style: secondary,
                      strutStyle: fixedLine(secondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.description_outlined),
            tooltip: l10n.tagDocuments(tag.name),
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  const _ColorDot(this.color);

  /// Null if it is not known.
  final int? color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color == null ? colors.surfaceContainerHighest : Color(color!),
        // Some colors are that of the page.
        border: Border.all(color: colors.outline),
      ),
      child: const SizedBox.square(dimension: 16),
    );
  }
}
