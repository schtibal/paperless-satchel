import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Shows rows of one height below each other. The first that is seen stays where
/// it is when others come or go.
class SteadyList<T> extends StatefulWidget {
  const SteadyList({
    required this.items,
    required this.idOf,
    required this.arrangement,
    required this.rowHeight,
    required this.controller,
    required this.rowOf,
    super.key,
  });

  final List<T> items;
  final int Function(T item) idOf;

  /// With another one, the list starts at the top.
  final int arrangement;

  /// Of each row.
  final double rowHeight;

  final ScrollController controller;
  final Widget Function(T item) rowOf;

  @override
  State<SteadyList<T>> createState() => _SteadyListState<T>();
}

class _SteadyListState<T> extends State<SteadyList<T>> {
  @override
  void didUpdateWidget(SteadyList<T> old) {
    super.didUpdateWidget(old);
    if (old.arrangement == widget.arrangement &&
        (old.items != widget.items || old.rowHeight != widget.rowHeight)) {
      _keepPlace(old);
    }
  }

  void _keepPlace(SteadyList<T> old) {
    final positions = widget.controller.positions;
    if (positions.length != 1 || !positions.single.hasPixels) return;
    final position = positions.single;
    if (old.items.isEmpty) return;

    // One that is mostly hidden does not count as seen.
    final top = (position.pixels / old.rowHeight).round().clamp(
      0,
      old.items.length - 1,
    );
    final hidden = position.pixels - top * old.rowHeight;
    final index = _indexNow(old.items, top);
    if (index == null) return;
    // Not a jump, which would end a drag.
    position.correctBy(
      index * widget.rowHeight +
          min(hidden, widget.rowHeight) -
          position.pixels,
    );
  }

  /// Where the one that was at [top] is, or else the next that is still there.
  int? _indexNow(List<T> before, int top) {
    final indexes = {
      for (final (index, item) in widget.items.indexed)
        widget.idOf(item): index,
    };
    for (final item in before.skip(top)) {
      if (indexes[widget.idOf(item)] case final index?) return index;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      key: ValueKey(widget.arrangement),
      controller: widget.controller,
      itemExtent: widget.rowHeight,
      itemCount: widget.items.length,
      itemBuilder: (_, index) {
        final item = widget.items[index];
        return KeyedSubtree(
          key: ValueKey(widget.idOf(item)),
          child: widget.rowOf(item),
        );
      },
    );
  }
}
