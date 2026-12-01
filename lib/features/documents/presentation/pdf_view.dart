import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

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
    super.key,
  });

  /// Another one for each PDF.
  final String name;

  final Uint8List bytes;
  final int initialPage;
  final PdfPageListener onPage;
  final PdfProblemBuilder problem;

  @override
  State<PdfView> createState() => _PdfViewState();
}

class _PdfViewState extends State<PdfView> {
  /// How much a double tap enlarges.
  static const _tapZoom = 2.5;

  /// How large a page gets by itself: A4 is then 880 wide.
  static const _largestFit = 880 / 595;

  final _controller = PdfViewerController();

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
