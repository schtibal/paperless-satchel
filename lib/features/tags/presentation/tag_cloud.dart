import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/tag_line.dart';
import 'package:paperless_satchel/features/tags/domain/cloud_size.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Tags beside each other, each sized by the number of its documents.
class TagCloud extends StatelessWidget {
  const TagCloud({
    required this.tags,
    required this.controller,
    required this.onOpen,
    super.key,
  });

  final List<DocumentTag> tags;
  final ScrollController controller;
  final void Function(DocumentTag tag) onOpen;

  @override
  Widget build(BuildContext context) {
    final counts = [for (final tag in tags) tag.documentCount ?? 0];
    final fewest = counts.isEmpty ? 0 : counts.reduce(min);
    final most = counts.isEmpty ? 0 : counts.reduce(max);

    return SingleChildScrollView(
      controller: controller,
      padding:
          const EdgeInsets.all(12) +
          EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      // As wide as the page, so that the whole page scrolls.
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            for (final (index, tag) in tags.indexed)
              _CloudTag(
                key: ValueKey(tag.id),
                tag: tag,
                size: cloudSize(counts[index], fewest: fewest, most: most),
                onOpen: () => onOpen(tag),
              ),
          ],
        ),
      ),
    );
  }
}

class _CloudTag extends StatelessWidget {
  const _CloudTag({
    required this.tag,
    required this.size,
    required this.onOpen,
    super.key,
  });

  final DocumentTag tag;

  /// Of the text.
  final double size;

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final color = tag.color == null
        ? theme.colorScheme.surfaceContainerHighest
        : Color(tag.color!);
    const radius = BorderRadius.all(Radius.circular(8));

    return Semantics(
      container: true,
      button: true,
      label: switch (tag.documentCount) {
        final count? => l10n.tagWithCount(tag.name, count),
        null => tag.name,
      },
      onTap: onOpen,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: radius,
        onTap: onOpen,
        // Large enough to touch, also around a small tag.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Ink(
              decoration: BoxDecoration(color: color, borderRadius: radius),
              padding: EdgeInsets.symmetric(
                horizontal: size / 2,
                vertical: size / 8,
              ),
              child: Text(
                tag.name,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge!.copyWith(
                  fontSize: size,
                  height: 1.2,
                  color: textColorOn(color),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
