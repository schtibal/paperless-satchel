import 'dart:io';

import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/app_database.dart';
import 'package:paperless_satchel/core/storage/encrypted_file.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/core/storage/protected_key_store.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

/// The cached files of all accounts, and their keys. Part of the store of
/// accounts, which lets one thing happen at a time.
///
/// While an account is logged in, its key is in secure storage. While it is
/// logged out and its files are kept, the key is in protected storage only.
class AccountFiles {
  AccountFiles({
    required this._secrets,
    required this._protected,
    required this._app,
    required this._folder,
  });

  static const keyPrefix = 'files.';
  static const _keptPrefix = 'kept_files.';

  final SecretStore _secrets;
  final ProtectedKeyStore _protected;
  final AppDatabase _app;
  final Directory _folder;
  final _open = <String, FileCache>{};

  /// The cache of an account that is logged in.
  Future<FileCache> open(String id, AccountDatabase database) async {
    if (_open[id] case final cache?) return cache;
    final stored = await _secrets.read(keyPrefix + id);
    final key = stored ?? newFileKey();
    final cache = FileCache(
      database: database,
      folder: _folderOf(id),
      key: key,
    );
    if (stored == null) {
      // What is there cannot be read any more, or is not encrypted.
      await cache.clear();
      await _secrets.write(keyPrefix + id, key);
    }
    // Left by a logout that was interrupted.
    if (await _isKept(id)) await _forgetKept(id);
    await cache.clean();
    return _open[id] = cache;
  }

  Future<void> close(String id) async => _open.remove(id)?.close();

  /// Moves the key of the files to protected storage, except that the ordinary
  /// one stays until [end]. Prompts. Returns whether there is something to keep.
  Future<bool> keep(String id) async {
    final key = await _secrets.read(keyPrefix + id);
    if (key == null) return false;
    await _protected.write(keyPrefix + id, key);
    try {
      await _app.setSetting(_keptPrefix + id, 'true');
    } on Object {
      await _deleteProtected(id);
      rethrow;
    }
    return true;
  }

  /// Deletes the files of an account that is about to be logged out.
  Future<void> clear(String id) async {
    try {
      await _open[id]?.clear();
    } on Object {
      // Never keeps a user from logging out. Entries without a file are deleted
      // when the cache is next opened.
    }
  }

  /// After the token is gone: deletes the key, and the files unless [kept].
  Future<void> end(String id, {required bool kept}) async {
    if (!kept) {
      await _delete(_folderOf(id));
      if (await _isKept(id)) await _forgetKept(id);
    }
    await _secrets.delete(keyPrefix + id);
  }

  /// The secrets with which an account that logs in gets its kept files back.
  /// Prompts if there are any. None when that fails.
  Future<Map<String, String>> keptSecrets(String id) async {
    if (!await _isKept(id)) return const {};
    final name = keyPrefix + id;
    // It is still there when the logout was interrupted.
    var key = await _secrets.read(name);
    try {
      key ??= await _protected.read(name);
    } on SecretStoreException {
      // Cancelled, or destroyed by the system.
    }
    return {name: ?key};
  }

  /// After [keptSecrets] have been stored. Without any, the files are lost.
  Future<void> endKeeping(String id, {required bool lost}) async {
    try {
      if (!await _isKept(id)) return;
      if (lost) await _delete(_folderOf(id));
      await _forgetKept(id);
    } on Exception {
      // Done when the cache is opened.
    }
  }

  /// Deletes everything of an account.
  Future<void> remove(String id) async {
    await _secrets.delete(keyPrefix + id);
    if (await _isKept(id)) await _forgetKept(id);
    await _delete(_folderOf(id));
  }

  /// At the start. [names] are those of all secrets, and [loggedIn] the accounts
  /// with a token. Finishes logouts, and deletes the files of all accounts that
  /// cannot read theirs: those of earlier versions are not encrypted.
  Future<void> clean({
    required Set<String> known,
    required Set<String> loggedIn,
    required Set<String> names,
  }) async {
    final used = <String>{};
    for (final id in known) {
      final hasKey = names.contains(keyPrefix + id);
      if (loggedIn.contains(id)) {
        if (hasKey) used.add(id);
      } else {
        if (hasKey) await _secrets.delete(keyPrefix + id);
        if (await _isKept(id)) used.add(id);
      }
    }
    try {
      if (!await _folder.exists()) return;
      await for (final entry in _folder.list()) {
        if (!used.contains(p.basename(entry.path))) await _delete(entry);
      }
    } on FileSystemException {
      // Tried again at the next start.
    }
  }

  Future<bool> _isKept(String id) async =>
      await _app.setting(_keptPrefix + id) != null;

  Future<void> _forgetKept(String id) async {
    await _deleteProtected(id);
    await _app.setSetting(_keptPrefix + id, null);
  }

  Future<void> _deleteProtected(String id) async {
    try {
      await _protected.delete(keyPrefix + id);
    } on SecretStoreException {
      // Such as without a screen lock, when the system has destroyed it.
    }
  }

  Directory _folderOf(String id) => Directory(p.join(_folder.path, id));

  /// What is in use cannot be deleted on Windows. The next start tries again.
  static Future<void> _delete(FileSystemEntity entry) async {
    try {
      if (await entry.exists()) await entry.delete(recursive: true);
    } on FileSystemException {
      // Nothing uses it without a key.
    }
  }
}
