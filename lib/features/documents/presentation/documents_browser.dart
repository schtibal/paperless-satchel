import 'dart:async';
import 'dart:math';

import 'package:flutter/semantics.dart';

import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_items.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/document_places.dart';
import 'package:paperless_satchel/features/documents/presentation/document_rows.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_footer.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

const _cardWidth = 240.0;
const _cardSpacing = 16.0;
const _gridPadding = EdgeInsets.fromLTRB(24, 8, 24, 24);

/// More documents are fetched when fewer windows than this are left.
const _windowsAhead = 3;

/// What a saved view shows of each document, beside its title.
class ViewFields {
  const ViewFields({required this.details, required this.showTags});

  /// The line below the title. Null for none.
  final String? Function(DocumentSummary document) details;

  /// Whether the list shows tags. The other views do not.
  final bool showTags;
}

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
    required this.list,
    required this.names,
    required this.view,
    required this.controller,
    required this.onOpen,
    required this.onMore,
    required this.onRetry,
    required this.onRefresh,
    this.fields,
    super.key,
  });

  final String accountId;

  /// At least one document.
  final DocumentsList list;

  final DocumentNames names;
  final DocumentsView view;
  final DocumentsScrollController controller;
  final void Function(DocumentSummary document) onOpen;

  /// Called when the end comes near, or the end of the documents that the
  /// server has confirmed. Can be called again before there are more.
  final VoidCallback onMore;

  /// Tries again after a failure to fetch more.
  final VoidCallback onRetry;

  /// Asks the server again, when the list is pulled down or a screen reader
  /// asks. Completes when the answer is there.
  final Future<void> Function() onRefresh;

  /// What a saved view shows of each document. The fields of the browser if
  /// null.
  final ViewFields? fields;

  @override
  State<DocumentsBrowser> createState() => _DocumentsBrowserState();
}

class _DocumentsBrowserState extends State<DocumentsBrowser> {
  /// The first document that can be seen, and how much of it cannot.
  int _top = 0;
  double _hidden = 0;

  DocumentsView? _view;
  DocumentPlaces? _places;

  bool _checkPlanned = false;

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
    _planCheck();
    final places = _places;
    final positions = widget.controller.positions;
    if (places == null || positions.length != 1) return;
    final offset = positions.single.pixels;
    _top = places.indexAt(offset);
    _hidden = max(0, offset - places.offsetOf(_top));
  }

  /// Asks for more after this frame, if the end is near. Not at once, because the
  /// list can be in the middle of its layout.
  void _planCheck() {
    if (_checkPlanned || !widget.list.hasMore) return;
    _checkPlanned = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkPlanned = false;
      if (!mounted) return;
      final positions = widget.controller.positions;
      if (positions.length != 1) return;
      final position = positions.single;
      final list = widget.list;
      final places = _places;
      // Saved documents after those that are confirmed are not the end.
      final left = list.confirmed < list.documents.length && places != null
          ? places.offsetOf(list.confirmed) -
                position.pixels -
                position.viewportDimension
          : position.extentAfter;
      if (left < _windowsAhead * position.viewportDimension) widget.onMore();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _planCheck();
        final bottom = MediaQuery.paddingOf(context).bottom;
        switch (widget.view) {
          case DocumentsView.list:
            final metrics = DocumentRowMetrics.of(context);
            final fields = widget.fields;
            String? subtitleOf(DocumentSummary document) => fields == null
                ? widget.names.correspondentOf(document)
                : fields.details(document);
            bool hasTags(DocumentSummary document) =>
                (fields?.showTags ?? true) && widget.names.hasTags(document);
            final places = RowPlaces([
              for (final document in widget.list.documents)
                metrics.height(
                  hasCorrespondent: subtitleOf(document) != null,
                  hasTags: hasTags(document),
                ),
            ], bottom: bottom);
            _keepPlace(places, constraints.maxHeight);
            return _rows(places, (document, onTap) {
              return DocumentRow(
                document: document,
                subtitle: subtitleOf(document),
                tags: hasTags(document) ? widget.names.tagsOf(document) : null,
                showDate: fields == null,
                metrics: metrics,
                onTap: onTap,
              );
            });
          case DocumentsView.compact:
            final height = DocumentCompactRow.height(context);
            final places = RowPlaces(
              List.filled(widget.list.documents.length, height),
              bottom: bottom,
            );
            _keepPlace(places, constraints.maxHeight);
            return _rows(places, (document, onTap) {
              return DocumentCompactRow(
                accountId: widget.accountId,
                document: document,
                subtitle: _subtitle(document),
                onTap: onTap,
              );
            });
          case DocumentsView.thumbnails:
            final width = constraints.maxWidth - _gridPadding.horizontal;
            final places = GridPlaces(
              count: widget.list.documents.length,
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

  /// The line below the title in the compact view and the grid: the fields of
  /// a saved view, or the date if null.
  String? _subtitle(DocumentSummary document) {
    final fields = widget.fields;
    return fields == null ? null : fields.details(document) ?? '';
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
  ) => _scrollView(
    bottom: places.bottom,
    documents: DocumentRows(
      places: places,
      itemBuilder: (context, index) {
        final document = widget.list.documents[index];
        return row(document, () => widget.onOpen(document));
      },
    ),
  );

  Widget _grid(GridPlaces places) => _scrollView(
    bottom: places.bottom,
    documents: SliverPadding(
      padding: _gridPadding.copyWith(bottom: 0),
      sliver: SliverGrid.builder(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: places.columns,
          mainAxisExtent: places.height,
          mainAxisSpacing: places.spacing,
          crossAxisSpacing: _cardSpacing,
        ),
        itemCount: places.count,
        itemBuilder: (context, index) {
          final document = widget.list.documents[index];
          return DocumentCard(
            accountId: widget.accountId,
            document: document,
            subtitle: _subtitle(document),
            onTap: () => widget.onOpen(document),
          );
        },
      ),
    ),
  );

  Widget _scrollView({required Widget documents, required double bottom}) {
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      semanticsLabel: l10n.refreshingDocuments,
      child: Semantics(
        customSemanticsActions: {
          CustomSemanticsAction(label: l10n.refreshDocuments): () =>
              unawaited(widget.onRefresh()),
        },
        child: CustomScrollView(
          key: ValueKey(_generation),
          controller: widget.controller,
          // A short list can be pulled too.
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            documents,
            DocumentsFooter(list: widget.list, onRetry: widget.onRetry),
            SliverPadding(padding: EdgeInsets.only(bottom: bottom)),
          ],
        ),
      ),
    );
  }
}
