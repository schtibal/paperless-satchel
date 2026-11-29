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
}
