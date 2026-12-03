import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import 'package:paperless_satchel/features/documents/domain/folded_pattern.dart';
import 'package:paperless_satchel/features/documents/domain/link_address.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';

/// Why a PDF cannot be shown.
enum PdfProblem { damaged, password }

/// Hears the page that is shown, counted from 1, and how many there are.
typedef PdfPageListener = void Function(int page, int count);

typedef PdfProblemBuilder = Widget Function(
  BuildContext context,
  PdfProblem problem,
);

typedef PdfViewBuilder = Widget Function({
  Key? key,
  required String name,
  required Uint8List bytes,
  required int initialPage,
  required PdfPageListener onPage,
  required PdfProblemBuilder problem,
  required PdfHandle handle,
  required ValueChanged<PdfLinkTarget> onLink,
});

/// What shows PDFs. Tests have another one.
final pdfViewProvider = Provider<PdfViewBuilder>((ref) => PdfView.new);

/// The pages of a PDF, or what [problem] gives when it cannot be shown.
///
/// The only widget that uses the PDF package, so that it can be replaced. It
/// gets the content, and neither an address nor a font manager, with which it would
/// make requests of its own.
class PdfView extends StatefulWidget {
  const PdfView({
    required this.name,
    required this.bytes,
    required this.initialPage,
    required this.onPage,
    required this.problem,
    required this.handle,
    required this.onLink,
    super.key,
  });

  /// Another one for each PDF.
  final String name;

  final Uint8List bytes;
  final int initialPage;
  final PdfPageListener onPage;
  final PdfProblemBuilder problem;

  /// What the page that shows it can ask of it.
  final PdfHandle handle;

  /// Hears a link that was touched.
  final ValueChanged<PdfLinkTarget> onLink;

  @override
  State<PdfView> createState() => _PdfViewState();
}

class _PdfViewState extends State<PdfView> implements PdfActions {
  /// How much a double tap enlarges.
  static const _tapZoom = 2.5;

  /// How large a page gets by itself: A4 is then 880 wide.
  static const _largestFit = 880 / 595;

  /// How many matches a search keeps.
  static const _maxMatches = 1000;

  final _controller = PdfViewerController();
  late final _searcher = PdfTextSearchSession(_controller)
    ..addListener(_onSearch);

  /// The search that is shown, if any.
  FoldedPattern? _pattern;

  @override
  void initState() {
    super.initState();
    widget.handle.attach(this);
  }

  @override
  void didUpdateWidget(PdfView old) {
    super.didUpdateWidget(old);
    if (!identical(old.handle, widget.handle)) {
      old.handle.detach(this);
      widget.handle.attach(this);
    }
  }

  @override
  void dispose() {
    widget.handle.detach(this);
    _searcher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PdfViewer.data(
      widget.bytes,
      sourceName: widget.name,
      controller: _controller,
      initialPageNumber: widget.initialPage,
      params: PdfViewerParams(
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        textSelectionParams: const PdfTextSelectionParams(enabled: false),
        // Tinted only under the mouse, so that pages look as they were made.
        linkHandlerParams: PdfLinkHandlerParams(
          onLinkTap: _onLink,
          linkColor: Colors.transparent,
          linkHoverColor: Theme.of(context).colorScheme.primary
              .withValues(alpha: 0.15),
        ),
        pagePaintCallbacks: [_searcher.pageTextMatchPaintCallback],
        // Scrolls like other lists on the device.
        scrollPhysics: PdfViewerParams.getScrollPhysics(context),
        // Fits the width again when that changes, unless the user has zoomed.
        sizeDelegateProvider: const PdfViewerSizeDelegateProviderSmart(
          smartMaxScale: _largestFit,
          maxPagesVisible: 1,
        ),
        onViewerReady: (_, controller) =>
            _tellPage(controller.pageNumber ?? widget.initialPage),
        onPageChanged: (page) {
          if (page != null) _tellPage(page);
        },
        onGeneralTap: (_, controller, details) {
          if (details.type == PdfViewerGeneralTapType.doubleTap) {
            _zoom(controller, details.documentPosition);
          }
          // Otherwise there would be a menu for text.
          return true;
        },
        loadingBannerBuilder: (_, _, _) =>
            const Center(child: CircularProgressIndicator()),
        errorBannerBuilder: (context, error, _, _) => widget.problem(
          context,
          error is PdfPasswordException
              ? PdfProblem.password
              : PdfProblem.damaged,
        ),
      ),
    );
  }

  void _onLink(PdfLink link) {
    if (link.url case final url?) {
      widget.onLink(AddressTarget(url));
    } else if (link.dest case final dest?) {
      widget.onLink(PageTarget(dest.pageNumber));
    }
  }

  @override
  Future<List<PdfOutlineEntry>> outline() async {
    if (!_controller.isReady) return const [];
    List<PdfOutlineEntry> entries(List<PdfOutlineNode> nodes) => [
      for (final node in nodes)
        PdfOutlineEntry(
          node.title,
          page: node.dest?.pageNumber,
          children: entries(node.children),
        ),
    ];
    try {
      return entries(await _controller.document.loadOutline());
    } on Object {
      // A damaged outline is none.
      return const [];
    }
  }

  @override
  void goToPage(int page) {
    // The package takes any number, and would fail on one that is not a page.
    if (!_controller.isReady || page < 1 || page > _controller.pageCount) {
      return;
    }
    unawaited(_controller.goToPage(pageNumber: page));
  }

  @override
  void search(String text, {required int fromPage}) {
    if (text.trim().isEmpty) return endSearch();
    final pattern = _pattern = FoldedPattern(text);
    _searcher.startTextSearch(
      pattern,
      // The pattern ignores case itself.
      caseInsensitive: false,
      startPageNumber: fromPage,
      maxResults: _maxMatches,
    );
    _onSearch();
  }

  @override
  void nextMatch() {
    final count = _searcher.matches.length;
    if (count == 0) return;
    final current = _searcher.currentIndex;
    unawaited(
      current == null || current >= count - 1
          ? _searcher.goToMatchOfIndex(0)
          : _searcher.goToNextMatch(),
    );
  }

  @override
  void previousMatch() {
    final count = _searcher.matches.length;
    if (count == 0) return;
    final current = _searcher.currentIndex;
    unawaited(
      current == null || current == 0
          ? _searcher.goToMatchOfIndex(count - 1)
          : _searcher.goToPrevMatch(),
    );
  }

  @override
  void endSearch() {
    _pattern = null;
    _searcher.resetTextSearch();
    widget.handle.report(const PdfSearchState());
  }

  void _onSearch() {
    final pattern = _pattern;
    if (pattern == null || !mounted) return;
    final complete = _searcher.isSearchComplete;
    widget.handle.report(
      PdfSearchState(
        active: true,
        count: _searcher.matches.length,
        current: _searcher.currentIndex,
        searching: _searcher.isSearching,
        progress: _searcher.searchProgress,
        limitReached: _searcher.isResultLimitReached,
        noText: complete && _searcher.matches.isEmpty && !pattern.sawText,
      ),
    );
  }

  /// After the frame, because the package may be in the middle of one.
  void _tellPage(int page) {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (!mounted || !_controller.isReady) return;
        widget.onPage(page, _controller.pageCount);
      })
      ..ensureVisualUpdate();
  }

  /// Enlarges what is at [position], or goes back when it is enlarged.
  void _zoom(PdfViewerController controller, Offset position) {
    final fit = min(
      _largestFit,
      controller.viewSize.width / controller.documentSize.width,
    );
    final isEnlarged = controller.currentZoom > fit * 1.05;
    unawaited(controller.setZoom(position, isEnlarged ? fit : fit * _tapZoom));
  }
}
