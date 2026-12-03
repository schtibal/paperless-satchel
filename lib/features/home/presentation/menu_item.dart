import 'package:material_ui/material_ui.dart';

/// One line of the main menu.
class MenuItem extends StatelessWidget {
  const MenuItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailing,
    this.indent = 0,
    this.oneLine = false,
    this.semanticsLabel,
    this.expanded,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// After the label.
  final Widget? trailing;

  /// Space before the icon, for lines below another.
  final double indent;

  /// Whether a long label ends with an ellipsis instead of wrapping.
  final bool oneLine;

  /// Read out instead of [label] and [trailing].
  final String? semanticsLabel;

  /// Whether lines below it are shown, for one that has them.
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = selected
        ? colors.onSecondaryContainer
        : colors.onSurfaceVariant;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      expanded: expanded,
      label: semanticsLabel,
      child: Material(
        color: selected ? colors.secondaryContainer : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: 16 + indent,
                end: 16,
                top: 4,
                bottom: 4,
              ),
              child: ExcludeSemantics(
                excluding: semanticsLabel != null,
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    children: [
                      Icon(icon, color: color),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: oneLine ? 1 : null,
                          overflow: oneLine ? TextOverflow.ellipsis : null,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: color,
                          ),
                        ),
                      ),
                      if (trailing case final trailing?) ...[
                        const SizedBox(width: 8),
                        // Gives way with large text, instead of overflowing.
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth / 3,
                          ),
                          child: trailing,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
