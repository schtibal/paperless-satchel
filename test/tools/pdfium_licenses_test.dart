import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../tools/pdfium_licenses.dart';

void main() {
  late Directory folder;

  void write(String path, List<int> bytes) => File(p.join(folder.path, path))
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('satchel_test_');
    addTearDown(() => folder.deleteSync(recursive: true));
    write('LICENSE', utf8.encode('Binaries'));
    write('licenses/zlib.txt', utf8.encode('Zlib\r\nsecond line  \n'));
    write('licenses/pdfium.txt', utf8.encode('The PDFium Authors'));
  });

  final separator = '-' * 80;

  test('PDFium comes first, then the rest by name', () {
    expect(
      combineLicenses(folder),
      'PDFium\n\nThe PDFium Authors\n'
      '$separator\n'
      'PDFium: pdfium-binaries\n\nBinaries\n'
      '$separator\n'
      'PDFium: zlib\n\nZlib\nsecond line\n',
    );
  });

  test('a text in Latin-1 can be read', () {
    write('licenses/icu.txt', latin1.encode('© Someone'));
    expect(combineLicenses(folder), contains('PDFium: icu\n\n© Someone\n'));
  });

  test('a line like the separator does not split a text', () {
    write('licenses/icu.txt', utf8.encode('before\n$separator\nafter'));
    expect(combineLicenses(folder), contains('before\n${'-' * 79}\nafter'));
  });

  test('a folder that is not an extracted release is refused', () {
    File(p.join(folder.path, 'licenses', 'pdfium.txt')).deleteSync();
    expect(() => combineLicenses(folder), throwsA(isA<FormatException>()));
  });
}
