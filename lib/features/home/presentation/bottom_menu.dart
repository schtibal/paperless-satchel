import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// How much wider to make entries with [widths], so that the edge at [available]
/// cuts through one of them and shows that there are more.
double cutOffSpace(List<double> widths, double available) {
  if (widths.fold<double>(0, (a, b) => a + b) <= available) return 0;
  final most = widths.reduce(max);
  for (var space = 0.0; space <= most; space++) {
    var start = 0.0;
    for (final width in widths) {
      final shown = (available - start) / (width + space);
      if (shown >= 0.25 && shown <= 0.75) return space;
      start += width + space;
    }
  }
  return 0;
}

/// The main menu at the bottom of a narrow window. Scrolls sideways.
class BottomMenu extends StatefulWidget {
  const BottomMenu({required this.selected, required this.onSelect, super.key});

  final MenuEntry selected;
  final void Function(MenuEntry entry) onSelect;

  @override
  State<BottomMenu> createState() => _BottomMenuState();
}

class _BottomMenuState extends State<BottomMenu> {
  static const _padding = 8.0;
  static const _minWidth = 84.0;

  final _selectedKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _showSelected();
  }

  @override
  void didUpdateWidget(BottomMenu old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _showSelected();
  }

  void _showSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _selectedKey.currentContext;
      if (context == null || !context.mounted) return;
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
      Scrollable.ensureVisible(
        context,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = theme.textTheme.labelMedium!;
    final widths = [
      for (final entry in MenuEntry.values)
        max(_minWidth, _textWidth(context, entry.label(l10n), style) + 16),
    ];

    return Material(
      color: theme.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final space = cutOffSpace(widths, constraints.maxWidth - _padding);
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: _padding),
              child: Row(
                children: [
                  for (final entry in MenuEntry.values)
                    SizedBox(
                      key: entry == widget.selected ? _selectedKey : null,
                      width: widths[entry.index] + space,
                      child: _Item(
                        entry: entry,
                        selected: entry == widget.selected,
                        style: style,
                        onTap: () => widget.onSelect(entry),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  double _textWidth(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width.ceilToDouble();
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.entry,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final MenuEntry entry;
  final bool selected;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = selected
        ? colors.onSecondaryContainer
        : colors.onSurfaceVariant;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 32,
                decoration: ShapeDecoration(
                  shape: const StadiumBorder(),
                  color: selected ? colors.secondaryContainer : null,
                ),
                child: Icon(entry.icon, color: color),
              ),
              const SizedBox(height: 4),
              Text(
                entry.label(AppLocalizations.of(context)),
                style: style.copyWith(color: color),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
