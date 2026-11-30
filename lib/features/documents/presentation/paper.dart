import 'package:material_ui/material_ui.dart';

/// Stands for a page of a document, in the proportions of A4.
class Paper extends StatelessWidget {
  const Paper({this.child, super.key});

  static const aspectRatio = 1 / 1.414;

  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return AspectRatio(
      aspectRatio: aspectRatio,
      child: DecoratedBox(
        // Above the child, which may fill the paper.
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
        ),
        child: ColoredBox(color: colors.surfaceContainerLowest, child: child),
      ),
    );
  }
}
