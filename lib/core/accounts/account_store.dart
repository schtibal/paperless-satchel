import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/app_database.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/database_opener.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

const _tokenPrefix = 'token.';
const _keyPrefix = 'key.';
const _appKey = 'key.app';
const _appFile = 'app.db';
const _selectedSetting = 'selected_account';

/// What SQLite may keep next to a database.
const _suffixes = ['', '-wal', '-shm', '-journal'];

/// An account, and whether its token is there.
class AccountStatus extends Equatable {
  const AccountStatus({
    required this.account,
    required this.loggedIn,
    this.loginNumber = 0,
  });

  final Account account;
  final bool loggedIn;

  /// Counts the logins since the app started, so that a new token is noticed.
  final int loginNumber;

  @override
  List<Object?> get props => [account, loggedIn, loginNumber];

  @override
  bool get stringify => false;
}

/// The accounts, their secrets and their databases.
///
/// Operations run one at a time, so that none sees another half done.
class AccountStore {
  AccountStore._(this._app, this._secrets, this._directories);

  /// Opens the app database and finishes what was interrupted.
  static Future<AccountStore> open({
    required SecretStore secrets,
    required AppDirectories directories,
  }) async {
    // Each account has its own database of the same class, in its own file.
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final app = await _openApp(secrets, directories);
    final store = AccountStore._(app, secrets, directories);
    try {
      await store._finishInterrupted();
    } on Object {
      await store.close();
      rethrow;
    }
    return store;
  }

  final AppDatabase _app;
  final SecretStore _secrets;
  final AppDirectories _directories;
  final _open = <String, AccountDatabase>{};
  final _caches = <String, FileCache>{};
  final _logins = <String, int>{};
  Future<void> _last = Future.value();

  static Future<AppDatabase> _openApp(
    SecretStore secrets,
    AppDirectories directories,
  ) async {
    final file = File(p.join(directories.databases.path, _appFile));
    var key = await secrets.read(_appKey);
    if (key == null && await file.exists()) {
      throw const DatabaseKeyMissingException();
    }
    if (!await _hasDatabases(directories.databases)) {
      // Left by an earlier install: the iOS keychain outlives the app.
      for (final name in await secrets.names()) {
        await secrets.delete(name);
      }
      key = null;
    }
    if (key == null) {
      key = newDatabaseKey();
      await secrets.write(_appKey, key);
    }
    return openNow(
      AppDatabase(
        await openEncrypted(
          file,
          key: key,
          schemaVersion: AppDatabase.currentVersion,
        ),
      ),
    );
  }

  static Future<bool> _hasDatabases(Directory folder) async {
    if (!await folder.exists()) return false;
    return folder.list().any((entry) => p.extension(entry.path) == '.db');
  }

  /// The accounts, in the order in which they were added.
  Future<List<AccountStatus>> list() => _inTurn(() async {
    return [
      for (final row in await _rows())
        if (!row.removing)
          AccountStatus(
            account: _account(row),
            loggedIn: await _secrets.read(_tokenPrefix + row.id) != null,
            loginNumber: _logins[row.id] ?? 0,
          ),
    ];
  });

  Future<String?> selectedId() => _inTurn(() => _app.setting(_selectedSetting));

  /// A setting of the app, which belongs to no account.
  Future<String?> setting(String name) => _inTurn(() => _app.setting(name));

  /// Saves a setting of the app, or deletes it when [value] is null.
  Future<void> setSetting(String name, String? value) =>
      _inTurn(() => _app.setSetting(name, value));

  Future<void> select(String id) => _inTurn(() async {
    await _row(id);
    await _app.setSetting(_selectedSetting, id);
  });

  /// Adds and selects an account. When it is there already, only its token is
  /// replaced. When this fails, all is as before.
  Future<Account> add({
    required Uri serverUrl,
    required String username,
    required String token,
  }) => _inTurn(() async {
    for (final row in await _rows()) {
      if (row.serverUrl != '$serverUrl' || row.username != username) continue;
      if (row.removing) {
        await _finishRemoval(row.id);
        break;
      }
      await _writingSecrets({_tokenPrefix + row.id: token}, () {
        return _app.setSetting(_selectedSetting, row.id);
      });
      _logins.update(row.id, (count) => count + 1, ifAbsent: () => 1);
      return _account(row);
    }

    final account = Account(
      id: randomHex(16),
      serverUrl: serverUrl,
      username: username,
    );
    await _writingSecrets({
      _keyPrefix + account.id: newDatabaseKey(),
      _tokenPrefix + account.id: token,
    }, () => _app.transaction(() => _insert(account)));
    return account;
  });

  Future<void> _insert(Account account) async {
    await _app
        .into(_app.accounts)
        .insert(
          AccountsCompanion.insert(
            id: account.id,
            serverUrl: '${account.serverUrl}',
            username: account.username,
          ),
        );
    await _app.setSetting(_selectedSetting, account.id);
  }

  /// Writes [secrets] and runs [action]. When either fails, the secrets are as
  /// they were.
  Future<void> _writingSecrets(
    Map<String, String> secrets,
    Future<void> Function() action,
  ) async {
    final before = <String, String?>{};
    try {
      for (final MapEntry(key: name, :value) in secrets.entries) {
        before[name] = await _secrets.read(name);
        await _secrets.write(name, value);
      }
      await action();
    } on Object {
      for (final MapEntry(key: name, :value) in before.entries) {
        await _restore(name, value);
      }
      rethrow;
    }
  }

  Future<void> _restore(String name, String? value) async {
    try {
      await (value == null
          ? _secrets.delete(name)
          : _secrets.write(name, value));
    } on SecretStoreException {
      // The first error matters more. What belongs to no account is deleted at
      // the next start.
    }
  }

  /// Deletes the token and the cached files. Everything else stays.
  Future<void> logOut(String id) => _inTurn(() async {
    await _row(id);
    try {
      await _caches[id]?.clear();
    } on Object {
      // Never keeps a user from logging out. Entries without a file are deleted
      // when the cache is next opened.
    }
    await _close(id);
    await _secrets.delete(_tokenPrefix + id);
    await _deleteCache(_cacheFolder(id));
  });

  /// Deletes the account and everything that belongs to it.
  Future<void> remove(String id) => _inTurn(() async {
    await _row(id);
    await _app.transaction(() async {
      await (_app.update(_app.accounts)..where((row) => row.id.equals(id)))
          .write(const AccountsCompanion(removing: Value(true)));
      if (await _app.setting(_selectedSetting) == id) {
        await _app.setSetting(_selectedSetting, null);
      }
    });
    await _finishRemoval(id);
  });

  /// The secrets of an account that is logged in.
  Future<AccountSecrets> secrets(String id) => _inTurn(() => _readSecrets(id));

  /// The database of an account that is logged in. Close it by logging out or
  /// removing the account, or by closing the store.
  Future<AccountDatabase> database(String id) => _inTurn(() => _database(id));

  Future<AccountDatabase> _database(String id) async {
    await _row(id);
    if (_open[id] case final database?) return database;
    final secrets = await _readSecrets(id);
    return _open[id] = await openNow(
      AccountDatabase(
        await openEncrypted(
          _file(id),
          key: secrets.databaseKey,
          schemaVersion: AccountDatabase.currentVersion,
        ),
        accountId: id,
      ),
    );
  }

  /// The cached files of an account that is logged in. Closed with its database.
  Future<FileCache> cache(String id) => _inTurn(() async {
    final database = await _database(id);
    if (_caches[id] case final cache?) return cache;
    final cache = FileCache(database: database, folder: _cacheFolder(id));
    await cache.clean();
    return _caches[id] = cache;
  });

  Future<void> close() => _inTurn(() async {
    for (final id in _open.keys.toList()) {
      await _close(id);
    }
    await _app.close();
  });

  Future<AccountSecrets> _readSecrets(String id) async {
    final token = await _secrets.read(_tokenPrefix + id);
    if (token == null) throw const NotLoggedInException();
    final key = await _secrets.read(_keyPrefix + id);
    if (key == null) throw const DatabaseKeyMissingException();
    return AccountSecrets(token: token, databaseKey: key);
  }

  Future<void> _finishInterrupted() async {
    final rows = await _rows();
    for (final row in rows) {
      if (row.removing) await _finishRemoval(row.id);
    }

    // Adding an account writes its secrets before its row.
    final known = {for (final row in rows) row.id};
    final names = await _secrets.names();
    for (final name in names) {
      if (name == _appKey) continue;
      final id = _idIn(name);
      if (id == null || known.contains(id)) continue;
      // The key of a file that is still there may be needed again.
      if (name.startsWith(_keyPrefix) && await _file(id).exists()) continue;
      await _secrets.delete(name);
    }
    await _deleteCachesExcept({
      for (final id in known)
        if (names.contains(_tokenPrefix + id)) id,
    });
  }

  /// Deletes what could not be deleted by logging out or removing.
  Future<void> _deleteCachesExcept(Set<String> ids) async {
    try {
      if (!await _directories.cache.exists()) return;
      await for (final entry in _directories.cache.list()) {
        if (!ids.contains(p.basename(entry.path))) await _deleteCache(entry);
      }
    } on FileSystemException {
      // Tried again at the next start.
    }
  }

  /// What is in use cannot be deleted on Windows. The next start tries again.
  Future<void> _deleteCache(FileSystemEntity entry) async {
    try {
      if (await entry.exists()) await entry.delete(recursive: true);
    } on FileSystemException {
      // Nothing uses it without a token.
    }
  }

  String? _idIn(String name) {
    for (final prefix in [_tokenPrefix, _keyPrefix]) {
      if (name.startsWith(prefix)) return name.substring(prefix.length);
    }
    return null;
  }

  /// The secrets go first, so that an interruption leaves only a file that
  /// cannot be read. The row goes last, so that the next start continues.
  Future<void> _finishRemoval(String id) async {
    await _close(id);
    await _secrets.delete(_tokenPrefix + id);
    await _secrets.delete(_keyPrefix + id);
    for (final suffix in _suffixes) {
      final file = File(_file(id).path + suffix);
      if (await file.exists()) await file.delete();
    }
    await _deleteCache(_cacheFolder(id));
    await (_app.delete(_app.accounts)..where((row) => row.id.equals(id))).go();
  }

  Future<void> _close(String id) async {
    await _caches.remove(id)?.close();
    await _open.remove(id)?.close();
  }

  Directory _cacheFolder(String id) =>
      Directory(p.join(_directories.cache.path, id));

  File _file(String id) => File(p.join(_directories.databases.path, '$id.db'));

  Future<List<AccountRow>> _rows() => (_app.select(
    _app.accounts,
  )..orderBy([(row) => OrderingTerm.asc(row.rowId)])).get();

  Future<AccountRow> _row(String id) async {
    for (final row in await _rows()) {
      if (row.id == id && !row.removing) return row;
    }
    throw ArgumentError('There is no such account');
  }

  Account _account(AccountRow row) => Account(
    id: row.id,
    serverUrl: Uri.parse(row.serverUrl),
    username: row.username,
  );

  Future<T> _inTurn<T>(Future<T> Function() action) {
    final result = _last.then((_) => action());
    _last = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
