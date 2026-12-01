import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/storage/database_errors.dart';

const _corrupt = 11;
const _notADatabase = 26;

final _keyFormat = RegExp(r'^[0-9a-f]{64}$');

bool isDatabaseKey(String text) => _keyFormat.hasMatch(text);

/// A new random 256-bit key, in hexadecimal.
String newDatabaseKey() => randomHex(32);

/// [bytes] secure random bytes, in hexadecimal.
String randomHex(int bytes) {
  final random = Random.secure();
  return [
    for (var i = 0; i < bytes; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}

/// Opens the encrypted [file], which is created when it does not exist.
///
/// Throws a [DatabaseOpenException] when its content cannot be used by an app
/// with [schemaVersion]. Never deletes anything.
Future<QueryExecutor> openEncrypted(
  File file, {
  required String key,
  required int schemaVersion,
}) async {
  if (!isDatabaseKey(key)) throw const DatabaseUnreadableException();
  await file.parent.create(recursive: true);
  final path = file.path;
  await Isolate.run(() => _examine(path, key, schemaVersion));
  return NativeDatabase.createInBackground(
    file,
    setup: (database) => applyDatabaseKey(database, key),
  );
}

/// Opens [database] at once, including migrations, and closes it on failure.
///
/// Drift opens on first use, and wraps what is thrown in its background
/// isolate. This throws the [DatabaseOpenException] itself.
Future<D> openNow<D extends GeneratedDatabase>(D database) async {
  try {
    await database.customSelect('SELECT 1').get();
    return database;
  } on Object catch (error) {
    await database.close();
    // Wrapped once for each way between the isolates.
    Object cause = error;
    while (cause is DriftRemoteException) {
      cause = cause.remoteCause;
    }
    if (cause is DatabaseOpenException) throw cause;
    rethrow;
  }
}

void _examine(String path, String key, int schemaVersion) {
  final memory = sqlite3.openInMemory();
  try {
    _requireEncryption(memory);
  } finally {
    memory.close();
  }
  if (!File(path).existsSync()) return;

  final database = sqlite3.open(path);
  try {
    applyDatabaseKey(database, key);
    final int version;
    try {
      database.select('SELECT count(*) FROM sqlite_master');
      version = database.userVersion;
    } on SqliteException catch (error) {
      if (error.resultCode == _corrupt || error.resultCode == _notADatabase) {
        throw const DatabaseUnreadableException();
      }
      rethrow;
    }
    if (version > schemaVersion) throw const DatabaseTooNewException();
  } finally {
    database.close();
  }
}

/// Checked again on each connection, because an unencrypted library would
/// accept the key and ignore it.
void applyDatabaseKey(Database database, String key) {
  if (!isDatabaseKey(key)) throw const DatabaseUnreadableException();
  _requireEncryption(database);
  try {
    database.execute('PRAGMA key = "x\'$key\'"');
  } on SqliteException {
    // Its text would contain the key.
    throw const DatabaseUnreadableException();
  }
}

void _requireEncryption(Database database) {
  if (database.select('PRAGMA cipher_version').isEmpty) {
    throw const EncryptionUnavailableException();
  }
}
