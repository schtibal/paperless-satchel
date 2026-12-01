import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/text_size.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

const _gap = 6.0;
const _padding = EdgeInsets.symmetric(horizontal: 8, vertical: 2);

/// How many tags with these [widths] fit on a line of the width [available],
/// [gap] apart. [restWidth] is the width of the text for those left out.
///
/// At least one, which is cut off when there is no room for it.
int fittingTags({
  required List<double> widths,
  required double available,
  required double gap,
  required double Function(int left) restWidth,
}) {
  var fitting = 0;
  var used = 0.0;
  for (var count = 1; count <= widths.length; count++) {
    used += widths[count - 1] + (count == 1 ? 0 : gap);
    if (used > available) break;
    final left = widths.length - count;
    if (left == 0 || used + gap + restWidth(left) <= available) fitting = count;
  }
  return fitting == 0 && widths.isNotEmpty ? 1 : fitting;
}

/// Black or white, whichever is easier to read on [color].
Color textColorOn(Color color) {
  final light = color.computeLuminance() + 0.05;
  return light / 0.05 >= 1.05 / light ? Colors.black : Colors.white;
}

/// Tags on one line, and the number of those that do not fit.
class TagLine extends StatelessWidget {
  const TagLine({required this.tags, super.key});

  final List<DocumentTag> tags;

  /// How high every line is.
  static double height(BuildContext context) =>
      lineHeight(context, _style(context)) + _padding.vertical;

  static TextStyle _style(BuildContext context) =>
      Theme.of(context).textTheme.labelMedium!;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final style = _style(context);
    final colors = Theme.of(context).colorScheme;
    // A little more, so that rounding cuts nothing off.
    double width(String text) => textSize(context, text, style).width + 1;

    return SizedBox(
      height: height(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = fittingTags(
            widths: [
              for (final tag in tags) width(tag.name) + _padding.horizontal,
            ],
            available: constraints.maxWidth,
            gap: _gap,
            restWidth: (left) => width(l10n.moreTags(left)),
          );
          final left = tags.length - count;
          return Row(
            spacing: _gap,
            children: [
              for (final tag in tags.take(count))
                Flexible(
                  child: _TagChip(tag: tag, style: style),
                ),
              if (left > 0)
                Text(
                  l10n.moreTags(left),
                  semanticsLabel: l10n.moreTagsLabel(left),
                  style: style.copyWith(color: colors.onSurfaceVariant),
                  strutStyle: fixedLine(style),
                  maxLines: 1,
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.tag, required this.style});

  final DocumentTag tag;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final color = tag.color == null
        ? Theme.of(context).colorScheme.surfaceContainerHighest
        : Color(tag.color!);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(6)),
      ),
      child: Padding(
        padding: _padding,
        child: Text(
          tag.name,
          style: style.copyWith(color: textColorOn(color)),
          strutStyle: fixedLine(style),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
