import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/synthetic_pdf.dart';

void main() {
  String pdf(List<List<String>> pages) =>
      latin1.decode(buildPdf(title: 'Title', pages: pages));

  test('has a page object for each page', () {
    final text = pdf([
      ['one'],
      ['two'],
    ]);

    expect('/Type /Page '.allMatches(text), hasLength(2));
    expect(text, contains('/Count 2'));
  });

  test('escapes characters that are special in PDF strings', () {
    expect(
      pdf([
        [r'a (b) \ c'],
      ]),
      contains(r'(a \(b\) \\ c) Tj'),
    );
  });

  test('cross-references point at their objects', () {
    final text = pdf([
      ['café'],
    ]);
    final offsets = RegExp(
      r'^(\d{10}) 00000 n ',
      multiLine: true,
    ).allMatches(text).map((match) => int.parse(match.group(1)!)).toList();

    expect(offsets, isNotEmpty);
    for (final (index, offset) in offsets.indexed) {
      expect(text.substring(offset), startsWith('${index + 1} 0 obj'));
    }
  });

  test('is the same every time', () {
    expect(
      pdf([
        ['one'],
      ]),
      pdf([
        ['one'],
      ]),
    );
  });

  test('rejects text that the built-in fonts cannot show', () {
    expect(
      () => pdf([
        ['日本語'],
      ]),
      throwsArgumentError,
    );
  });

  group('with links, an outline and names', () {
    const area = (left: 56.0, bottom: 700.0, right: 300.0, top: 720.0);

    String full() => latin1.decode(
      buildPdf(
        title: 'Title',
        pages: [
          ['Contents'],
          ['Chapter'],
          ['End'],
        ],
        links: {
          0: [
            const PdfTestLink(area, page: 1),
            const PdfTestLink(area, name: 'end'),
            const PdfTestLink(area, uri: 'https://example.com/a?b=c'),
          ],
        },
        outline: const [
          PdfTestOutline(
            'Chapter',
            1,
            children: [PdfTestOutline('Section', 2)],
          ),
        ],
        names: {'end': 2, 'nowhere': 9},
      ),
    );

    test('has link annotations on their page', () {
      final text = full();
      expect('/Subtype /Link'.allMatches(text), hasLength(3));
      expect(text, contains('/Annots ['));
      expect(text, contains('/Rect [56 700 300 720]'));
      expect(text, contains('/URI (https://example.com/a?b=c)'));
      expect(text, contains('/Dest (end)'));
    });

    test('has an outline with levels', () {
      final text = full();
      expect(text, contains('/Type /Outlines'));
      expect(text, contains('/Title (Chapter)'));
      expect(text, contains('/Title (Section)'));
      expect(text, contains('/Outlines '));
    });

    test('has named destinations, also broken ones', () {
      final text = full();
      expect(text, contains('/Dests'));
      expect(text, contains('/end ['));
      expect(text, contains('/nowhere [9]'));
    });

    test('cross-references point at their objects', () {
      final text = full();
      final offsets = RegExp(
        r'^(\d{10}) 00000 n ',
        multiLine: true,
      ).allMatches(text).map((match) => int.parse(match.group(1)!)).toList();
      for (final (index, offset) in offsets.indexed) {
        expect(text.substring(offset), startsWith('${index + 1} 0 obj'));
      }
    });

    test('a PDF without them is as before', () {
      expect(
        latin1.decode(
          buildPdf(
            title: 'Title',
            pages: [
              ['one'],
            ],
          ),
        ),
        isNot(contains('/Annots')),
      );
    });
  });
}
