import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// The PDFium release that licenses/pdfium.txt belongs to.
const _release = 'chromium%2F8125';

List<String> _lines(String path) => File(path).readAsLinesSync();

void main() {
  // In tests, Flutter does not load the licenses that are in the app.
  test('the app has the licenses of PDFium and what it contains', () {
    expect(
      _lines('pubspec.yaml'),
      containsAllInOrder(['  licenses:', '    - licenses/pdfium.txt']),
    );

    final texts = <String, String>{
      for (final entry in _lines(
        'licenses/pdfium.txt',
      ).join('\n').split('\n${'-' * 80}\n'))
        entry.split('\n').first: entry,
    };
    expect(texts['PDFium'], contains('PDFium Authors'));
    expect(texts['PDFium: freetype'], contains('FreeType'));
    expect(texts, hasLength(greaterThan(15)));
  });

  // After an update, run tools/pdfium_licenses.dart with the new release.
  test('they are those of the release that is built in', () {
    final config = jsonDecode(
      File('.dart_tool/package_config.json').readAsStringSync(),
    ) as Map<String, Object?>;
    final package = (config['packages']! as List<Object?>)
        .cast<Map<String, Object?>>()
        .firstWhere((package) => package['name'] == 'pdfium_dart');
    final source = File(
      p.join(
        p.fromUri(package['rootUri']! as String),
        'lib',
        'src',
        'pdfium_archive_integrity.dart',
      ),
    ).readAsStringSync();
    expect(source, contains("pdfiumRelease = '$_release'"));
  });
}
