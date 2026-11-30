// Writes licenses/pdfium.txt from an extracted release of PDFium.
// Run from the repository root: dart tools/pdfium_licenses.dart <folder>
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

const _pdfium = 'pdfium.txt';

/// What Flutter puts between two licenses.
final _separator = '-' * 80;

void main(List<String> arguments) {
  if (arguments.length != 1) {
    stderr.writeln('Usage: dart tools/pdfium_licenses.dart <folder>');
    exitCode = 64;
    return;
  }
  try {
    final text = combineLicenses(Directory(arguments.single));
    File(p.join('licenses', _pdfium)).writeAsStringSync(text);
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  }
}

/// All licenses in an extracted release, in the format of Flutter.
String combineLicenses(Directory folder) {
  final licenses = Directory(p.join(folder.path, 'licenses'));
  final pdfium = File(p.join(licenses.path, _pdfium));
  final binaries = File(p.join(folder.path, 'LICENSE'));
  if (!pdfium.existsSync() || !binaries.existsSync()) {
    throw const FormatException('Not an extracted release of PDFium.');
  }
  final others = [
    for (final file in licenses.listSync().whereType<File>())
      if (p.basename(file.path) != _pdfium) file,
  ]..sort((a, b) => a.path.compareTo(b.path));

  return [
    _entry('PDFium', pdfium),
    _entry('PDFium: pdfium-binaries', binaries),
    for (final file in others)
      _entry('PDFium: ${p.basenameWithoutExtension(file.path)}', file),
  ].join('$_separator\n');
}

String _entry(String name, File file) {
  final lines = [
    for (final line in LineSplitter.split(_read(file)))
      // Would otherwise split the text.
      line.trimRight() == _separator
          ? _separator.substring(1)
          : line.trimRight(),
  ];
  return '$name\n\n${lines.join('\n').trim()}\n';
}

String _read(File file) {
  final bytes = file.readAsBytesSync();
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}
