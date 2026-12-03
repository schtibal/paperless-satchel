import 'dart:typed_data';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';
import 'package:paperless_satchel/features/documents/domain/link_address.dart';
import 'package:paperless_satchel/features/documents/presentation/document_file_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_view.dart';

/// Stands for the real PDF widget, which needs a native library.
class FakePdfView extends StatefulWidget {
  const FakePdfView({
    required this.name,
    required this.bytes,
    required this.initialPage,
    required this.onPage,
    required this.problem,
    required this.handle,
    required this.onLink,
    super.key,
  });

  final String name;
  final Uint8List bytes;
  final int initialPage;
  final PdfPageListener onPage;
  final PdfProblemBuilder problem;
  final PdfHandle handle;
  final ValueChanged<PdfLinkTarget> onLink;

  /// What the outline of every fake PDF is.
  static List<PdfOutlineEntry> outlineEntries = const [];

  /// How many pages every fake PDF has.
  static int pages = 12;

  @override
  State<FakePdfView> createState() => FakePdfViewState();
}

class FakePdfViewState extends State<FakePdfView> implements PdfActions {
  PdfProblem? _problem;

  /// What the page asked for, such as `page 4` or `search bill from 2`.
  final calls = <String>[];

  void fail(PdfProblem problem) => setState(() => _problem = problem);

  /// As if [target] were touched.
  void touch(PdfLinkTarget target) => widget.onLink(target);

  /// As if the search found this.
  void found(PdfSearchState state) => widget.handle.report(state);

  @override
  void initState() {
    super.initState();
    widget.handle.attach(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onPage(widget.initialPage, FakePdfView.pages);
    });
  }

  @override
  void dispose() {
    widget.handle.detach(this);
    super.dispose();
  }

  @override
  Future<List<PdfOutlineEntry>> outline() async => FakePdfView.outlineEntries;

  @override
  void goToPage(int page) {
    calls.add('page $page');
    widget.onPage(page, FakePdfView.pages);
  }

  @override
  void search(String text, {required int fromPage}) =>
      calls.add('search $text from $fromPage');

  @override
  void nextMatch() => calls.add('next');

  @override
  void previousMatch() => calls.add('previous');

  @override
  void endSearch() {
    calls.add('end');
    widget.handle.report(const PdfSearchState());
  }

  @override
  Widget build(BuildContext context) {
    if (_problem case final problem?) return widget.problem(context, problem);
    return const SizedBox.expand();
  }
}

/// A file of a document.
DocumentReady fakeDocumentFile(String name) =>
    DocumentReady(name: name, bytes: Uint8List(0));

/// Shows [FakePdfView] for documents whose file is what [files] gives. By default
/// there is one.
List<Override> pdfOverrides([
  Stream<DocumentFileState> Function(DocumentKey key)? files,
]) => [
  pdfViewProvider.overrideWithValue(FakePdfView.new),
  documentFileProvider.overrideWith(
    (ref, key) =>
        (files ?? (_) => Stream.value(fakeDocumentFile('made-up')))(key),
  ),
];

extension PdfTester on WidgetTester {
  FakePdfView get pdf => widget(find.byType(FakePdfView));

  FakePdfViewState get pdfState => state(find.byType(FakePdfView));
}
