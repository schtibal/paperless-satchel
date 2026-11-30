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
        decoration: BoxDecoration(
          color: colors.surfaceContainerLowest,
          border: Border.all(color: colors.outlineVariant),
        ),
        child: child,
      ),
    );
  }
}
