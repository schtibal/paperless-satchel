import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/source_rules.dart';
import '../support/text_rules.dart';

/// Every hand-written source file in lib/, by its path with forward slashes.
Map<String, String> _sources() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => p.extension(file.path) == '.dart');
  return {
    for (final file in files)
      if (p.posix.joinAll(p.split(file.path)) case final path
          when !path.startsWith('lib/l10n/generated/') &&
              !path.endsWith('.g.dart'))
        path: file.readAsStringSync(),
  };
}

void main() {
  final sources = _sources();

  // The rules below would pass if no files were found.
  test('the source files are found', () {
    expect(
      sources.keys,
      containsAll([
        'lib/app.dart',
        'lib/features/home/presentation/home_page.dart',
      ]),
    );
  });

  test('lib/ follows the layer rules', () {
    expect([
      for (final MapEntry(:key, :value) in sources.entries)
        ...checkSource(key, value),
    ], isEmpty);
  });

  test('lib/ has no hard-coded user-facing text', () {
    expect([
      for (final MapEntry(:key, :value) in sources.entries)
        ...checkText(key, value),
    ], isEmpty);
  });
}
