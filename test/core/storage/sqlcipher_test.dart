import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

const _rightKey = '11';
const _wrongKey = '22';

/// A raw 256-bit key made of one repeated byte.
String _keyPragma(String byte) => 'PRAGMA key = "x\'${byte * 32}\'"';

/// Shows that the bundled library is SQLCipher, and that it encrypts.
void main() {
  late File file;

  setUp(() {
    final folder = Directory.systemTemp.createTempSync('satchel_test_');
    addTearDown(() => folder.deleteSync(recursive: true));
    file = File(p.join(folder.path, 'test.db'));
  });

  void create() {
    final database = sqlite3.open(file.path);
    try {
      database
        ..execute(_keyPragma(_rightKey))
        ..execute('CREATE TABLE notes (body TEXT)')
        ..execute("INSERT INTO notes VALUES ('secret text')");
    } finally {
      database.close();
    }
  }

  List<Object?> read({String? key}) {
    final database = sqlite3.open(file.path);
    try {
      if (key != null) database.execute(_keyPragma(key));
      return [
        for (final row in database.select('SELECT body FROM notes'))
          row['body'],
      ];
    } finally {
      database.close();
    }
  }

  test('the library is SQLCipher', () {
    final database = sqlite3.openInMemory();
    addTearDown(database.close);
    expect(database.select('PRAGMA cipher_version'), isNotEmpty);
  });

  test('the right key opens the file', () {
    create();
    expect(read(key: _rightKey), ['secret text']);
  });

  test('another key does not open the file', () {
    create();
    expect(() => read(key: _wrongKey), throwsA(isA<SqliteException>()));
  });

  test('the file does not open without a key', () {
    create();
    expect(read, throwsA(isA<SqliteException>()));
  });

  test('the file holds neither the plain header nor the text', () {
    create();
    final content = latin1.decode(file.readAsBytesSync());
    expect(content, isNot(contains('SQLite format 3')));
    expect(content, isNot(contains('secret text')));
  });
}
