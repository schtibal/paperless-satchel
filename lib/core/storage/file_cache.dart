import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/database_opener.dart';
import 'package:paperless_satchel/core/storage/encrypted_file.dart';

/// What a cached file is of its document. The names are stored: do not rename.
enum CachedKind { thumbnail, document }

/// The account was logged out or removed.
class CacheClosedException implements Exception {
  const CacheClosedException();
}

class CachedFile {
  const CachedFile({
    required this.name,
    required this.bytes,
    required this.modified,
    required this.downloaded,
  });

  /// Another one after each download. Says nothing about the document.
  final String name;

  final Uint8List bytes;

  /// When the server last changed the document, as known at the download.
  final DateTime modified;

  final DateTime downloaded;
}

/// The files of one account that can be downloaded again, and their manifest in
/// its database. Their contents are encrypted with a key of the account.
///
/// The system may delete files at any time. Operations run one at a time. A file
/// is complete before it gets an entry, and what has no entry is not used.
class FileCache {
  FileCache({
    required this._database,
    required this._folder,
    required this._key,
    this._now = DateTime.now,
  });

  final AccountDatabase _database;
  final Directory _folder;
  final String _key;
  final DateTime Function() _now;
  Future<void> _last = Future.value();
  bool _closed = false;

  /// What was changed or damaged is not found.
  Future<CachedFile?> find(CachedKind kind, int documentId) =>
      _inTurn(() async {
        final row = await _row(kind, documentId);
        if (row == null) return null;
        final bytes = await readEncryptedFile(_file(row.fileName), key: _key);
        if (bytes == null) return null;
        return CachedFile(
          name: row.fileName,
          bytes: bytes,
          modified: row.modified,
          downloaded: row.downloaded,
        );
      });

  /// Replaces what is cached. When this fails, that stays.
  Future<CachedFile> save(
    CachedKind kind,
    int documentId, {
    required DateTime modified,
    required Uint8List bytes,
  }) => _inTurn(() async {
    final before = await _row(kind, documentId);
    // A new name, so that an entry never refers to half a file.
    final name = randomHex(16);
    final file = _file(name);
    final downloaded = _now();
    try {
      await _folder.create(recursive: true);
      await writeEncryptedFile(file, key: _key, bytes: bytes);
      await _database
          .into(_database.cachedFiles)
          .insertOnConflictUpdate(
            CachedFilesCompanion.insert(
              kind: kind.name,
              documentId: documentId,
              modified: modified,
              downloaded: downloaded,
              fileName: name,
            ),
          );
    } on Object {
      await _delete(file);
      rethrow;
    }
    if (before != null) await _delete(_file(before.fileName));
    return CachedFile(
      name: name,
      bytes: bytes,
      modified: modified,
      downloaded: downloaded,
    );
  });

  /// Deletes what is cached of a document.
  Future<void> delete(CachedKind kind, int documentId) => _inTurn(() async {
    final row = await _row(kind, documentId);
    if (row == null) return;
    final entry = _database.delete(_database.cachedFiles)
      ..where((entry) => entry.fileName.equals(row.fileName));
    await entry.go();
    await _delete(_file(row.fileName));
  });

  /// Deletes files without an entry, and entries without a file.
  Future<void> clean() => _inTurn(() async {
    final rows = await _database.select(_database.cachedFiles).get();
    final files = {
      if (await _folder.exists())
        await for (final entry in _folder.list()) p.basename(entry.path),
    };
    await _database.transaction(() async {
      for (final row in rows) {
        if (!files.remove(row.fileName)) {
          final entry = _database.delete(_database.cachedFiles)
            ..where((entry) => entry.fileName.equals(row.fileName));
          await entry.go();
        }
      }
    });
    for (final name in files) {
      await _delete(_file(name));
    }
  });

  /// Deletes everything.
  Future<void> clear() => _inTurn(() async {
    await _database.delete(_database.cachedFiles).go();
    await _delete(_folder);
  });

  /// Waits for what has begun, and refuses everything else.
  Future<void> close() => _inTurn(() async => _closed = true);

  Future<CachedFileRow?> _row(CachedKind kind, int documentId) {
    final query = _database.select(_database.cachedFiles)
      ..where((row) => row.kind.equals(kind.name))
      ..where((row) => row.documentId.equals(documentId));
    return query.getSingleOrNull();
  }

  File _file(String name) => File(p.join(_folder.path, name));

  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _last.then((_) {
      if (_closed) throw const CacheClosedException();
      return action();
    });
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// What cannot be deleted is found again by [clean].
  static Future<void> _delete(FileSystemEntity entry) async {
    try {
      await entry.delete(recursive: true);
    } on FileSystemException {
      // In use, or already gone.
    }
  }
}
