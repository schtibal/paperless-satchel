@Tags(['contract'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import '../tools/src/synthetic_pdf.dart';
import 'support/server.dart';

const _area = (left: 56.0, bottom: 760.0, right: 400.0, top: 790.0);

/// What a PDF holds of links, outline and names: its text, with each
/// compressed stream inflated, so that object streams can be searched.
String _contents(Uint8List bytes) {
  final raw = latin1.decode(bytes);
  final parts = StringBuffer(raw);
  final streams = RegExp('stream\r?\n');
  for (final match in streams.allMatches(raw)) {
    final end = raw.indexOf('endstream', match.end);
    if (end < 0) continue;
    try {
      parts.write(
        latin1.decode(
          zlib.decode(bytes.sublist(match.end, end)),
          allowInvalid: true,
        ),
      );
    } on FormatException {
      // Not compressed with Flate.
    }
  }
  return parts.toString();
}

/// Which of the parts of [pdf] that the viewer uses are there.
Map<String, bool> _parts(String pdf) => {
  'links': pdf.contains('/Link'),
  'addresses': pdf.contains('/URI'),
  'outline': pdf.contains('/Outlines'),
  'named destinations': pdf.contains('/Dests') || pdf.contains('/Names'),
};

Future<int> _upload(String title) => adminApi.upload(
  'links-test.pdf',
  buildPdf(
    title: title,
    pages: [
      ['Contents of a test of links'],
      ['Chapter one'],
      ['Chapter two'],
    ],
    links: {
      0: [
        const PdfTestLink(_area, page: 1),
        const PdfTestLink(_area, name: 'two'),
        const PdfTestLink(_area, uri: 'https://example.com/a?b=c'),
      ],
    },
    outline: const [
      PdfTestOutline(
        'Chapter one',
        1,
        children: [PdfTestOutline('Chapter two', 2)],
      ),
    ],
    names: {'two': 2},
  ),
  fields: {
    'title': [title],
  },
);

/// Changes the server's setting for archived versions until the test ends.
Future<void> _generateArchives(String? setting) async {
  final configs = expectStatus(await adminApi.get('config/'), 200).list;
  final id = (configs.single! as Map<String, Object?>)['id'];
  final before =
      (configs.single! as Map<String, Object?>)['archive_file_generation'];
  expectStatus(
    await adminApi.patch('config/$id/', {'archive_file_generation': setting}),
    200,
  );
  addTearDown(
    () => adminApi.patch('config/$id/', {'archive_file_generation': before}),
  );
}

/// Uploads a PDF with links, outline and names, and reports what its archived
/// version, if any, and its original have.
Future<(bool, Map<String, bool>, Map<String, bool>)> _kept(String title) async {
  final id = await _upload(title);
  addTearDown(() => adminApi.delete('documents/$id/'));
  final metadata = expectStatus(
    await adminApi.get('documents/$id/metadata/'),
    200,
  ).object;
  final original = expectStatus(
    await adminApi.get('documents/$id/download/', {'original': 'true'}),
    200,
  );
  final shown = expectStatus(
    await adminApi.get('documents/$id/download/'),
    200,
  );
  return (
    metadata['has_archive_version'] == true,
    _parts(_contents(original.bytes)),
    _parts(_contents(shown.bytes)),
  );
}

const _all = {
  'links': true,
  'addresses': true,
  'outline': true,
  'named destinations': true,
};

void main() {
  test(
    'a PDF with text keeps its links, as it has no archived version',
    () async {
      final (archived, original, shown) = await _kept('Links test');
      expect(archived, isFalse);
      expect(original, _all);
      expect(shown, _all);
    },
    timeout: uploadTimeout,
  );

  test(
    'an archived version that the server makes of all loses links',
    () async {
      await _generateArchives('always');
      final (archived, original, shown) = await _kept('Links test archived');
      expect(archived, isTrue);
      expect(original, _all);
      expect(shown, {
        'links': false,
        'addresses': false,
        'outline': true,
        'named destinations': false,
      });
    },
    timeout: uploadTimeout,
  );
}
