// Draws made-up PDFs with the real PDF package. Changes nothing. Run by hand, on an emulator or on Windows:
// flutter test integration_test/pdf_test.dart -d <device>
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/link_address.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';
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

  final boundary = GlobalKey();
  final pages = <(int, int)>[];
  final links = <PdfLinkTarget>[];
  PdfProblem? problem;
  var count = 0;
  late PdfHandle handle;

  setUp(() {
    pages.clear();
    links.clear();
    problem = null;
    handle = PdfHandle();
  });

  ({String name, Uint8List bytes}) write(List<int> bytes) =>
      (name: 'made-up-${++count}', bytes: Uint8List.fromList(bytes));

  List<int> pdf({int count = 3}) => buildPdf(
    title: 'Made up',
    pages: [
      for (var page = 1; page <= count; page++)
        [for (var line = 0; line < 20; line++) 'Page $page, made-up text'],
    ],
  );

  Future<void> show(
    WidgetTester tester,
    ({String name, Uint8List bytes}) file, {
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
                name: file.name,
                bytes: file.bytes,
                initialPage: initialPage,
                onPage: (page, count) => pages.add((page, count)),
                handle: handle,
                onLink: links.add,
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

  group('links, outline and search', () {
    // The upper half of the first page.
    const upper = (left: 0.0, bottom: 421.0, right: 595.0, top: 842.0);

    /// Touches the middle of the upper half of the first page.
    Future<void> touchUpper(WidgetTester tester) async {
      final view = tester.getRect(find.byType(PdfView));
      await tester.tapAt(Offset(view.center.dx, view.top + view.width * 0.3));
      await waitUntil(tester, () => true);
    }

    testWidgets('a reference tells its page', (tester) async {
      final file = write(
        buildPdf(
          title: 'Links',
          pages: [
            ['Contents'],
            ['One'],
            ['Two'],
          ],
          links: {
            0: [const PdfTestLink(upper, page: 2)],
          },
        ),
      );
      await show(tester, file);
      await waitUntil(tester, () => pages.isNotEmpty);
      await touchUpper(tester);
      expect(links, [const PageTarget(3)]);
    });

    testWidgets('a web link tells its address, and opens nothing', (
      tester,
    ) async {
      final requests = _NoRequests();
      final before = HttpOverrides.current;
      HttpOverrides.global = requests;
      addTearDown(() => HttpOverrides.global = before);
      final file = write(
        buildPdf(
          title: 'Links',
          // Taller than a phone held upright, which would centre one page.
          pages: [
            ['A link'],
            ['More'],
            ['More'],
          ],
          links: {
            0: [const PdfTestLink(upper, uri: 'https://example.com/a?b=c')],
          },
        ),
      );
      await show(tester, file);
      await waitUntil(tester, () => pages.isNotEmpty);
      await touchUpper(tester);
      expect(links, [AddressTarget(Uri.parse('https://example.com/a?b=c'))]);
      expect(requests.clients, 0);
    });

    testWidgets('an address that is only text is a link too', (tester) async {
      final file = write(
        buildPdf(
          title: 'Text',
          // Taller than a phone held upright, which would centre one page.
          pages: [
            [for (var line = 0; line < 20; line++) 'https://example.com/text'],
            ['More'],
            ['More'],
          ],
        ),
      );
      await show(tester, file);
      await waitUntil(tester, () => pages.isNotEmpty);
      final view = tester.getRect(find.byType(PdfView));
      final scale = view.width / 595;
      // The middle of the third line, which is from 92 to 105 points from the
      // top, and from 57 to 207 from the left: safe for the margin of the
      // viewer.
      await tester.tapAt(
        Offset(view.left + 132 * scale, view.top + 98 * scale),
      );
      await waitUntil(tester, () => true);
      expect(links, [AddressTarget(Uri.parse('https://example.com/text'))]);
    });

    testWidgets('the outline has its levels and pages', (tester) async {
      final file = write(
        buildPdf(
          title: 'Outline',
          pages: [
            ['Contents'],
            ['One'],
            ['Two'],
          ],
          outline: const [
            PdfTestOutline('One', 1, children: [PdfTestOutline('Two', 2)]),
          ],
        ),
      );
      await show(tester, file);
      await waitUntil(tester, () => pages.isNotEmpty);
      expect(await handle.outline(), const [
        PdfOutlineEntry(
          'One',
          page: 2,
          children: [PdfOutlineEntry('Two', page: 3)],
        ),
      ]);
    });

    testWidgets('goes to pages that exist, and ignores others', (tester) async {
      await show(tester, write(pdf(count: 5)));
      await waitUntil(tester, () => pages.isNotEmpty);
      handle
        ..goToPage(99)
        ..goToPage(0)
        ..goToPage(4);
      await waitUntil(tester, () => pages.last.$1 == 4);
      expect(problem, isNull);
    });

    Future<PdfSearchState> searchFor(WidgetTester tester, String text) async {
      handle.search(text, fromPage: 1);
      await waitUntil(
        tester,
        () => handle.searchState.active && !handle.searchState.searching,
      );
      return handle.searchState;
    }

    testWidgets('search ignores case and diacritics, and finds across lines', (
      tester,
    ) async {
      await show(
        tester,
        write(
          buildPdf(
            title: 'Search',
            pages: [
              ['Herr Müller', 'Your electricity', 'bill for May'],
              ['MULLER again'],
            ],
          ),
        ),
      );
      await waitUntil(tester, () => pages.isNotEmpty);
      expect((await searchFor(tester, 'muller')).count, 2);
      expect((await searchFor(tester, 'electricity bill')).count, 1);
      final none = await searchFor(tester, 'zzz');
      expect(none.count, 0);
      expect(none.noText, isFalse);
      handle.endSearch();
      await tester.pump();
      expect(handle.searchState.active, isFalse);
    });

    testWidgets('search says when a document has no text', (tester) async {
      await show(
        tester,
        write(buildPdf(title: 'Empty', pages: [<String>[], <String>[]])),
      );
      await waitUntil(tester, () => pages.isNotEmpty);
      expect((await searchFor(tester, 'bill')).noText, isTrue);
    });
  });
}
