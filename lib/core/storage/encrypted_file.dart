import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/storage/database_opener.dart';

/// A file could not be encrypted or written. Holds no path, key or content.
class FileNotEncryptedException implements Exception {
  const FileNotEncryptedException();

  @override
  String toString() => 'A file could not be encrypted';
}

/// A new random 256-bit key, in hexadecimal.
String newFileKey() => randomHex(32);

/// Writes a new [file], which only [key] can read, and only under its name.
///
/// It is an SQLCipher database of one row. Every part of it is encrypted and
/// authenticated, before it gets to the disk.
Future<void> writeEncryptedFile(
  File file, {
  required String key,
  required List<int> bytes,
}) async {
  final path = file.path;
  if (!await Isolate.run(() => _write(path, key, bytes))) {
    throw const FileNotEncryptedException();
  }
}

/// The content of a [file]. Null when there is none that was written with [key]
/// under this name, and is as it was.
Future<Uint8List?> readEncryptedFile(File file, {required String key}) {
  final path = file.path;
  return Isolate.run(() => _read(path, key));
}

/// Whether it worked. Errors stay here: theirs hold the key or the content.
bool _write(String path, String key, List<int> bytes) {
  final file = File(path);
  if (file.existsSync()) return false;
  try {
    final database = sqlite3.open(path);
    try {
      applyDatabaseKey(database, key);
      // Nothing is changed, so there is nothing to go back to.
      database.execute('PRAGMA journal_mode = OFF');
      database.execute('PRAGMA temp_store = MEMORY');
      database.execute(
        'CREATE TABLE file (name TEXT NOT NULL, content BLOB NOT NULL)',
      );
      database.execute('INSERT INTO file VALUES (?, ?)', [
        p.basename(path),
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
      ]);
    } finally {
      database.close();
    }
    return true;
  } on Object {
    try {
      file.deleteSync();
    } on FileSystemException {
      // Never there, or not used without an entry in the manifest.
    }
    return false;
  }
}

Uint8List? _read(String path, String key) {
  try {
    final database = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      applyDatabaseKey(database, key);
      // Without this, a changed last page is read as zeros, without an error.
      if (database.select('PRAGMA cipher_integrity_check').isNotEmpty) {
        return null;
      }
      final row = database.select('SELECT name, content FROM file').single;
      if (row['name'] != p.basename(path)) return null;
      return row['content'] as Uint8List;
    } finally {
      database.close();
    }
  } on Object {
    return null;
  }
}
