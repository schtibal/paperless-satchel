import 'dart:io';

import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';
import 'package:paperless_satchel/features/documents/presentation/document_file_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_view.dart';

/// Stands for the real PDF widget, which needs a native library.
class FakePdfView extends StatefulWidget {
  const FakePdfView({
    required this.file,
    required this.initialPage,
    required this.onPage,
    required this.problem,
    super.key,
  });

  final File file;
  final int initialPage;
  final PdfPageListener onPage;
  final PdfProblemBuilder problem;

  @override
  State<FakePdfView> createState() => FakePdfViewState();
}

class FakePdfViewState extends State<FakePdfView> {
  PdfProblem? _problem;

  void fail(PdfProblem problem) => setState(() => _problem = problem);

  @override
  Widget build(BuildContext context) {
    if (_problem case final problem?) return widget.problem(context, problem);
    return const SizedBox.expand();
  }
}

/// Shows [FakePdfView] for documents whose file is what [files] gives. By default
/// there is one.
List<Override> pdfOverrides([
  Stream<DocumentFileState> Function(DocumentKey key)? files,
]) => [
  pdfViewProvider.overrideWithValue(FakePdfView.new),
  documentFileProvider.overrideWith(
    (ref, key) =>
        (files ?? (_) => Stream.value(DocumentReady(File('made-up.pdf'))))(key),
  ),
];

extension PdfTester on WidgetTester {
  FakePdfView get pdf => widget(find.byType(FakePdfView));

  FakePdfViewState get pdfState => state(find.byType(FakePdfView));
}
