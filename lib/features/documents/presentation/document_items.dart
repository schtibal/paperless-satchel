import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/paper.dart';
import 'package:paperless_satchel/features/documents/presentation/tag_line.dart';
import 'package:paperless_satchel/shared/text_size.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail.dart';

const _rowPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);
const _thumbnailWidth = 60.0;

/// A document in the list: text only.
class DocumentRow extends StatelessWidget {
  const DocumentRow({
    required this.document,
    required this.subtitle,
    required this.tags,
    required this.metrics,
    required this.onTap,
    this.showDate = true,
    this.onLongPress,
    super.key,
  });

  final DocumentSummary document;

  /// The line below the title, such as the correspondent. Empty while it is on
  /// the way. Null for no line.
  final String? subtitle;

  /// Whether the date is beside the title.
  final bool showDate;

  /// What touching and holding does, if anything.
  final VoidCallback? onLongPress;

  /// Empty while they are on the way. Null for no line.
  final List<DocumentTag>? tags;

  final DocumentRowMetrics metrics;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: _rowPadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: metrics.title,
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  spacing: 16,
                  children: [
                    Expanded(
                      child: Text(
                        document.title,
                        style: theme.textTheme.titleMedium,
                        strutStyle: fixedLine(theme.textTheme.titleMedium),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (showDate)
                      ConstrainedBox(
                        // Leaves something of the title, when text is large.
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.6,
                        ),
                        child: Text(
                          MaterialLocalizations.of(context)
                              .formatShortDate(document.created),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: secondary,
                          ),
                          strutStyle: fixedLine(theme.textTheme.bodySmall),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (subtitle case final subtitle?)
              SizedBox(
                height: metrics.correspondent,
                child: Text(
                  subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(color: secondary),
                  strutStyle: fixedLine(theme.textTheme.bodyMedium),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (tags case final tags?)
              Padding(
                padding: const EdgeInsets.only(top: DocumentRowMetrics.tagGap),
                child: TagLine(tags: tags),
              ),
          ],
        ),
      ),
    );
  }
}

/// How high the lines of a [DocumentRow] are.
class DocumentRowMetrics {
  DocumentRowMetrics.of(BuildContext context)
    : title = max(
        lineHeight(context, Theme.of(context).textTheme.titleMedium),
        lineHeight(context, Theme.of(context).textTheme.bodySmall),
      ),
      correspondent = lineHeight(
        context,
        Theme.of(context).textTheme.bodyMedium,
      ),
      tags = TagLine.height(context);

  static const tagGap = 4.0;

  final double title;
  final double correspondent;
  final double tags;

  double height({required bool hasCorrespondent, required bool hasTags}) => max(
    56,
    _rowPadding.vertical +
        title +
        (hasCorrespondent ? correspondent : 0) +
        (hasTags ? tagGap + tags : 0),
  );
}

/// A document in the compact view.
class DocumentCompactRow extends StatelessWidget {
  const DocumentCompactRow({
    required this.accountId,
    required this.document,
    required this.onTap,
    this.subtitle,
    this.onLongPress,
    super.key,
  });

  final String accountId;
  final DocumentSummary document;
  final VoidCallback onTap;

  /// The line below the title, instead of the date.
  final String? subtitle;

  /// What touching and holding does, if anything.
  final VoidCallback? onLongPress;

  static double height(BuildContext context) =>
      _rowPadding.vertical +
      max(
        (_thumbnailWidth / Paper.aspectRatio).ceilToDouble(),
        lineHeight(context, Theme.of(context).textTheme.bodyLarge) +
            lineHeight(context, Theme.of(context).textTheme.bodySmall),
      );

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: _rowPadding,
        child: Row(
          children: [
            SizedBox(
              width: _thumbnailWidth,
              child: Thumbnail(accountId: accountId, document: document),
            ),
            const SizedBox(width: 16),
            Expanded(child: _Summary(document, subtitle)),
          ],
        ),
      ),
    );
  }
}

/// A document in the grid.
class DocumentCard extends StatelessWidget {
  const DocumentCard({
    required this.accountId,
    required this.document,
    required this.onTap,
    this.subtitle,
    this.onLongPress,
    super.key,
  });

  final String accountId;
  final DocumentSummary document;
  final VoidCallback onTap;

  /// The line below the title, instead of the date.
  final String? subtitle;

  /// What touching and holding does, if anything.
  final VoidCallback? onLongPress;

  static double height(BuildContext context) =>
      220 + MediaQuery.textScalerOf(context).scale(48);

  @override
  Widget build(BuildContext context) {
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Thumbnail(accountId: accountId, document: document),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: _Summary(document, subtitle),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title, and the date or [subtitle].
class _Summary extends StatelessWidget {
  const _Summary(this.document, this.subtitle);

  final DocumentSummary document;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          document.title,
          style: theme.textTheme.bodyLarge,
          strutStyle: fixedLine(theme.textTheme.bodyLarge),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          subtitle ??
              MaterialLocalizations.of(context)
                  .formatShortDate(document.created),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          strutStyle: fixedLine(theme.textTheme.bodySmall),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
