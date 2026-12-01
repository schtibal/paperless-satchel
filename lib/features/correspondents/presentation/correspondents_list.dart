import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/presentation/correspondent_row.dart';

/// Shows correspondents below each other. The first that is seen stays where it
/// is when others come or go.
class CorrespondentsList extends StatefulWidget {
  const CorrespondentsList({
    required this.correspondents,
    required this.arrangement,
    required this.rowHeight,
    required this.controller,
    required this.onOpen,
    super.key,
  });

  final List<Correspondent> correspondents;

  /// With another one, the list starts at the top.
  final int arrangement;

  /// Of each row.
  final double rowHeight;

  final ScrollController controller;
  final void Function(Correspondent correspondent) onOpen;

  @override
  State<CorrespondentsList> createState() => _CorrespondentsListState();
}

class _CorrespondentsListState extends State<CorrespondentsList> {
  @override
  void didUpdateWidget(CorrespondentsList old) {
    super.didUpdateWidget(old);
    if (old.arrangement == widget.arrangement &&
        (old.correspondents != widget.correspondents ||
            old.rowHeight != widget.rowHeight)) {
      _keepPlace(old);
    }
  }

  void _keepPlace(CorrespondentsList old) {
    final positions = widget.controller.positions;
    if (positions.length != 1 || !positions.single.hasPixels) return;
    final position = positions.single;
    if (old.correspondents.isEmpty) return;

    // One that is mostly hidden does not count as seen.
    final top = (position.pixels / old.rowHeight).round().clamp(
      0,
      old.correspondents.length - 1,
    );
    final hidden = position.pixels - top * old.rowHeight;
    final index = _indexNow(old.correspondents, top);
    if (index == null) return;
    // Not a jump, which would end a drag.
    position.correctBy(
      index * widget.rowHeight +
          min(hidden, widget.rowHeight) -
          position.pixels,
    );
  }

  /// Where the one that was at [top] is, or else the next that is still there.
  int? _indexNow(List<Correspondent> before, int top) {
    final indexes = {
      for (final (index, item) in widget.correspondents.indexed) item.id: index,
    };
    for (final item in before.skip(top)) {
      if (indexes[item.id] case final index?) return index;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      key: ValueKey(widget.arrangement),
      controller: widget.controller,
      itemExtent: widget.rowHeight,
      itemCount: widget.correspondents.length,
      itemBuilder: (_, index) {
        final correspondent = widget.correspondents[index];
        return CorrespondentRow(
          key: ValueKey(correspondent.id),
          correspondent: correspondent,
          onOpen: () => widget.onOpen(correspondent),
        );
      },
    );
  }
}
