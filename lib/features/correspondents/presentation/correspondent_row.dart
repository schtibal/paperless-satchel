import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/text_size.dart';

const _padding = EdgeInsetsDirectional.fromSTEB(16, 8, 4, 8);

/// A correspondent in the list.
class CorrespondentRow extends StatelessWidget {
  const CorrespondentRow({
    required this.correspondent,
    required this.onOpen,
    super.key,
  });

  final Correspondent correspondent;

  /// Shows the documents.
  final VoidCallback onOpen;

  /// The same for all rows.
  static double height(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final second = lineHeight(context, theme.bodyMedium);
    return max(
      64,
      _padding.vertical +
          lineHeight(context, theme.titleMedium) +
          (_isStacked(context) ? 2 * second : second),
    );
  }

  /// Whether text is too large for count and date beside each other.
  static bool _isStacked(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(14) > 18;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final count = Text(
      l10n.documentCount(correspondent.documentCount),
      style: secondary,
      strutStyle: fixedLine(secondary),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final date = switch (correspondent.lastDocument) {
      final last? => _LastDocument(date: last, style: secondary),
      null => null,
    };

    return Padding(
      padding: _padding,
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    correspondent.name,
                    style: theme.textTheme.titleMedium,
                    strutStyle: fixedLine(theme.textTheme.titleMedium),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (_isStacked(context)) ...[
                    count,
                    ?date,
                  ] else
                    Row(
                      spacing: 16,
                      children: [
                        Expanded(child: count),
                        ?date,
                      ],
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.description_outlined),
            tooltip: l10n.correspondentDocuments(correspondent.name),
            onPressed: onOpen,
          ),
        ],
      ),
    );
  }
}

class _LastDocument extends StatelessWidget {
  const _LastDocument({required this.date, required this.style});

  final DateTime date;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = MaterialLocalizations.of(context).formatShortDate(date);

    return Text(
      text,
      semanticsLabel: AppLocalizations.of(context).lastDocumentLabel(text),
      style: style,
      strutStyle: fixedLine(style),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
