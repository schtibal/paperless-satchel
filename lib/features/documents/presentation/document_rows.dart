import 'package:flutter/rendering.dart';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/presentation/document_places.dart';

/// Documents below each other, of different heights. With [RowPlaces], the time to
/// scroll does not depend on how many there are.
class DocumentRows extends SliverMultiBoxAdaptorWidget {
  DocumentRows({
    required this.places,
    required IndexedWidgetBuilder itemBuilder,
    super.key,
  }) : super(
         delegate: SliverChildBuilderDelegate(
           itemBuilder,
           childCount: places.count,
         ),
       );

  final RowPlaces places;

  @override
  RenderDocumentRows createRenderObject(BuildContext context) =>
      RenderDocumentRows(
        childManager: context as SliverMultiBoxAdaptorElement,
        places: places,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderDocumentRows renderObject,
  ) => renderObject.places = places;
}

class RenderDocumentRows extends RenderSliverFixedExtentBoxAdaptor {
  RenderDocumentRows({required super.childManager, required this._places});

  RowPlaces _places;
  set places(RowPlaces value) {
    if (identical(value, _places)) return;
    _places = value;
    markNeedsLayout();
  }

  @override
  double? get itemExtent => null;

  @override
  ItemExtentBuilder get itemExtentBuilder =>
      (index, _) => index < _places.count ? _places.heightOf(index) : null;

  // The parameters called itemExtent are unused, and deprecated in Flutter.

  @override
  double indexToLayoutOffset(double itemExtent, int index) =>
      _places.offsetOf(index.clamp(0, _places.count));

  @override
  int getMinChildIndexForScrollOffset(double scrollOffset, double itemExtent) =>
      _places.rowAt(scrollOffset);

  @override
  int getMaxChildIndexForScrollOffset(double scrollOffset, double itemExtent) =>
      _places.rowAt(scrollOffset);

  @override
  double computeMaxScrollOffset(
    SliverConstraints constraints,
    double itemExtent,
  ) => _places.offsetOf(_places.count);

  // Flutter would guess from the rows that it has built.
  @override
  double estimateMaxScrollOffset(
    SliverConstraints constraints, {
    int? firstIndex,
    int? lastIndex,
    double? leadingScrollOffset,
    double? trailingScrollOffset,
  }) => _places.offsetOf(_places.count);
}
