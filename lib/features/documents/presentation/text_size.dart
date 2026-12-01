import 'package:material_ui/material_ui.dart';

/// The size of [text] on one line, as [Text] shows it.
Size textSize(BuildContext context, String text, TextStyle? style) {
  var effective = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    effective = effective.copyWith(fontWeight: FontWeight.bold);
  }
  final painter = TextPainter(
    text: TextSpan(text: text, style: effective),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: 1,
  )..layout();
  final size = painter.size;
  painter.dispose();
  return size;
}

/// Keeps a line as high as [style] says. Some scripts would make it higher, and
/// heights are computed before the text is known.
StrutStyle? fixedLine(TextStyle? style) => style == null
    ? null
    : StrutStyle.fromTextStyle(style, forceStrutHeight: true);

/// The height of a line of text.
double lineHeight(BuildContext context, TextStyle? style) =>
    textSize(context, ' ', style).height.ceilToDouble();
