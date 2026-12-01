import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_items.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/document_places.dart';

const _cardWidth = 240.0;
const _cardSpacing = 16.0;
const _gridPadding = EdgeInsets.fromLTRB(24, 8, 24, 24);

/// Lets the browser say where a view starts. Stays the same when the view
/// changes, so that the page can offer it to the system.
class DocumentsScrollController extends ScrollController {
  DocumentsScrollController() : super(keepScrollOffset: false);

  double _start = 0;

  @override
  double get initialScrollOffset => _start;
}

/// Shows documents in a view, and keeps its place when the view or the window
/// changes.
class DocumentsBrowser extends StatefulWidget {
  const DocumentsBrowser({
    required this.accountId,
    required this.documents,
    required this.names,
    required this.view,
    required this.controller,
    required this.onOpen,
    super.key,
  });

  final String accountId;

  /// At least one.
  final List<DocumentSummary> documents;

  final DocumentNames names;
  final DocumentsView view;
  final DocumentsScrollController controller;
  final void Function(DocumentSummary document) onOpen;

  @override
  State<DocumentsBrowser> createState() => _DocumentsBrowserState();
}

class _DocumentsBrowserState extends State<DocumentsBrowser> {
  /// The first document that can be seen, and how much of it cannot.
  int _top = 0;
  double _hidden = 0;

  DocumentsView? _view;
  DocumentPlaces? _places;

  /// Another one is another widget, which starts at its own place.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.controller
      .._start = 0
      ..addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    final places = _places;
    final positions = widget.controller.positions;
    if (places == null || positions.length != 1) return;
    final offset = positions.single.pixels;
    _top = places.indexAt(offset);
    _hidden = max(0, offset - places.offsetOf(_top));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bottom = MediaQuery.paddingOf(context).bottom;
        switch (widget.view) {
          case DocumentsView.list:
            final metrics = DocumentRowMetrics.of(context);
            final places = RowPlaces([
              for (final document in widget.documents)
                metrics.height(
                  hasCorrespondent:
                      widget.names.correspondentOf(document) != null,
                  hasTags: widget.names.tagsOf(document) != null,
                ),
            ], bottom: bottom);
            _keepPlace(places, constraints.maxHeight);
            return _rows(places, (document, onTap) {
              return DocumentRow(
                document: document,
                correspondent: widget.names.correspondentOf(document),
                tags: widget.names.tagsOf(document),
                metrics: metrics,
                onTap: onTap,
              );
            });
          case DocumentsView.compact:
            final height = DocumentCompactRow.height(context);
            final places = RowPlaces(
              List.filled(widget.documents.length, height),
              bottom: bottom,
            );
            _keepPlace(places, constraints.maxHeight);
            return _rows(places, (document, onTap) {
              return DocumentCompactRow(
                accountId: widget.accountId,
                document: document,
                onTap: onTap,
              );
            });
          case DocumentsView.thumbnails:
            final width = constraints.maxWidth - _gridPadding.horizontal;
            final places = GridPlaces(
              count: widget.documents.length,
              columns: max(1, (width / (_cardWidth + _cardSpacing)).ceil()),
              height: DocumentCard.height(context),
              spacing: _cardSpacing,
              top: _gridPadding.top,
              bottom: _gridPadding.bottom + bottom,
            );
            _keepPlace(places, constraints.maxHeight);
            return _grid(places);
        }
      },
    );
  }

  /// Starts again at the same document if it is elsewhere now.
  void _keepPlace(DocumentPlaces places, double windowHeight) {
    final before = _places;
    final viewChanged = _view != widget.view;
    _places = places;
    _view = widget.view;
    if (before == null) return;

    final top = min(_top, places.count - 1);
    if (!viewChanged &&
        top == _top &&
        top < before.count &&
        places.offsetOf(top) == before.offsetOf(top)) {
      return;
    }
    _top = top;
    _hidden = viewChanged ? 0 : min(_hidden, places.heightOf(top));
    final end = max(0.0, places.extent - windowHeight);
    widget.controller._start = min(places.offsetOf(top) + _hidden, end);
    _generation++;
  }

  Widget _rows(
    RowPlaces places,
    Widget Function(DocumentSummary document, VoidCallback onTap) row,
  ) => ListView.builder(
    key: ValueKey(_generation),
    controller: widget.controller,
    padding: EdgeInsets.only(bottom: places.bottom),
    itemCount: places.count,
    itemExtentBuilder: (index, _) =>
        index < places.count ? places.heightOf(index) : null,
    itemBuilder: (context, index) {
      final document = widget.documents[index];
      return row(document, () => widget.onOpen(document));
    },
  );

  Widget _grid(GridPlaces places) => GridView.builder(
    key: ValueKey(_generation),
    controller: widget.controller,
    padding: _gridPadding.copyWith(bottom: places.bottom),
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: places.columns,
      mainAxisExtent: places.height,
      mainAxisSpacing: places.spacing,
      crossAxisSpacing: _cardSpacing,
    ),
    itemCount: places.count,
    itemBuilder: (context, index) {
      final document = widget.documents[index];
      return DocumentCard(
        accountId: widget.accountId,
        document: document,
        onTap: () => widget.onOpen(document),
      );
    },
  );
}
