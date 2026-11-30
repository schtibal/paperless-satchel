// Draws made-up PDFs with the real PDF package. Changes nothing but a temporary
// folder. Run by hand, on an emulator or on Windows:
// flutter test integration_test/pdf_test.dart -d <device>
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'package:paperless_satchel/features/documents/presentation/pdf_view.dart';

import '../tools/src/synthetic_pdf.dart';

/// Fails when something tries to make a request.
class _NoRequests extends HttpOverrides {
  int clients = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    clients++;
    throw StateError('A request');
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory folder;
  final boundary = GlobalKey();
  final pages = <(int, int)>[];
  PdfProblem? problem;

  setUp(() async {
    final parent = await getTemporaryDirectory();
    folder = await parent.createTemp('pdf_test');
    pages.clear();
    problem = null;
  });
  tearDown(() async {
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // Windows does not delete what is still open.
    }
  });

  File write(List<int> bytes) =>
      File(p.join(folder.path, 'made-up.pdf'))..writeAsBytesSync(bytes);

  List<int> pdf({int count = 3}) => buildPdf(
    title: 'Made up',
    pages: [
      for (var page = 1; page <= count; page++)
        [for (var line = 0; line < 20; line++) 'Page $page, made-up text'],
    ],
  );

  Future<void> show(
    WidgetTester tester,
    File file, {
    int initialPage = 1,
    double? height,
    double? width,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: height,
            width: width,
            child: RepaintBoundary(
              key: boundary,
              child: PdfView(
                file: file,
                initialPage: initialPage,
                onPage: (page, count) => pages.add((page, count)),
                problem: (_, found) {
                  problem = found;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> waitUntil(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Time for the pages to be drawn.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(done(), isTrue);
  }

  /// How many pixels are nearly black, which is only text.
  Future<int> darkPixels(WidgetTester tester) async {
    final render =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    image.dispose();
    var dark = 0;
    for (var i = 0; i < data.length; i += 4) {
      if (data[i] < 64 && data[i + 1] < 64 && data[i + 2] < 64) dark++;
    }
    return dark;
  }

  testWidgets('draws a PDF, and makes no request', (tester) async {
    final requests = _NoRequests();
    final before = HttpOverrides.current;
    HttpOverrides.global = requests;
    addTearDown(() => HttpOverrides.global = before);
    // A font that the device does not have.
    final source = latin1.decode(pdf()).replaceAll('/Helvetica', '/MadeUpFnt');
    await show(tester, write(latin1.encode(source)));
    await waitUntil(tester, () => pages.isNotEmpty);
    expect(pages.last, (1, 3));
    expect(await darkPixels(tester), greaterThan(200));
    expect(problem, isNull);
    expect(requests.clients, 0);
  });

  testWidgets('scrolls to the next page, and tells so', (tester) async {
    await show(tester, write(pdf()));
    await waitUntil(tester, () => pages.isNotEmpty);
    for (var i = 0; i < 30 && pages.last.$1 == 1; i++) {
      await tester.drag(find.byType(PdfView), const Offset(0, -200));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await waitUntil(tester, () => pages.last.$1 > 1);
    expect(pages.last.$2, 3);
  });

  testWidgets('starts on a page, and keeps it when the size changes', (
    tester,
  ) async {
    final file = write(pdf(count: 5));
    await show(tester, file, initialPage: 3);
    await waitUntil(tester, () => pages.isNotEmpty && pages.last.$1 == 3);
    await show(tester, file, initialPage: 3, height: 300);
    await waitUntil(tester, () => true);
    expect(pages.last, (3, 5));
    await show(tester, file, initialPage: 3);
    await waitUntil(tester, () => true);
    expect(pages.last, (3, 5));
  });

  testWidgets('a page fits the width again, and a double tap enlarges', (
    tester,
  ) async {
    final file = write(pdf());

    /// Whether there is background at the right of the page.
    Future<bool> fits() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      final last = 4 * (image.width * (image.height ~/ 4) + image.width - 2);
      image.dispose();
      return data[last] != 255 || data[last + 2] != 255;
    }

    await show(tester, file, width: 340);
    await waitUntil(tester, () => pages.isNotEmpty);
    expect(await fits(), isTrue);
    await show(tester, file, width: 200);
    await waitUntil(tester, () => true);
    expect(await fits(), isTrue);

    // A double tap works from there.
    final narrow = await darkPixels(tester);
    final corner = tester.getTopLeft(find.byType(PdfView));
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(corner + const Offset(60, 60));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.tapAt(corner + const Offset(60, 60));
      await waitUntil(tester, () => true);
      expect(await fits(), i == 1);
    }
    expect(await darkPixels(tester), closeTo(narrow, narrow * 0.2 + 5));

    await show(tester, file, width: 340);
    await waitUntil(tester, () => true);
    expect(await fits(), isTrue);
  });

  testWidgets('a damaged PDF is a problem', (tester) async {
    await show(tester, write(utf8.encode('%PDF-1.4 and nothing else')));
    await waitUntil(tester, () => problem != null);
    expect(problem, PdfProblem.damaged);
    expect(pages, isEmpty);
  });

  testWidgets('a file that is gone is a problem', (tester) async {
    await show(tester, File(p.join(folder.path, 'gone.pdf')));
    await waitUntil(tester, () => problem != null);
    expect(problem, PdfProblem.damaged);
  });

  testWidgets('a PDF with a password is a problem', (tester) async {
    final made = '00' * 32;
    final source = latin1
        .decode(pdf())
        .replaceFirst(
          'trailer\n<< ',
          'trailer\n<< /ID [<00112233> <00112233>] /Encrypt << /Filter /Standard '
              '/V 1 /R 2 /O <$made> /U <$made> /P -4 >> ',
        );
    await show(tester, write(latin1.encode(source)));
    await waitUntil(tester, () => problem != null);
    expect(problem, PdfProblem.password);
  });
}
