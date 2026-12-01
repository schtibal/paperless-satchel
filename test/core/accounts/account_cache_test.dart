import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_protected_key_store.dart';
import '../../support/fake_secret_store.dart';

const _kind = CachedKind.thumbnail;

final _modified = DateTime.utc(2026, 11, 30);

/// The cached files of accounts.
void main() {
  late FakeSecretStore secrets;
  late FakeProtectedKeyStore protected;
  late AppDirectories directories;
  late AccountStore store;

  Future<AccountStore> open() => AccountStore.open(
    secrets: secrets,
    protectedKeys: protected,
    directories: directories,
  );

  setUp(() async {
    directories = fakeAppDirectories();
    secrets = FakeSecretStore();
    protected = FakeProtectedKeyStore();
    store = await open();
    addTearDown(() => store.close());
  });

  Future<void> restart() async {
    await store.close();
    store = await open();
  }

  Future<Account> add([String username = 'user']) => store.add(
    serverUrl: Uri.parse('https://docs.example.com'),
    username: username,
    token: 'token',
  );

  /// The file on the disk.
  Future<File> save(Account account, [int id = 7]) async {
    final cache = await store.cache(account.id);
    final file = await cache.save(
      _kind,
      id,
      modified: _modified,
      bytes: Uint8List.fromList([1]),
    );
    return File(p.join(directories.cache.path, account.id, file.name));
  }

  Future<CachedFile?> find(Account account, [int id = 7]) async =>
      (await store.cache(account.id)).find(_kind, id);

  /// The files and folders in the cache.
  Set<String> cached() => {
    if (directories.cache.existsSync())
      for (final entry in directories.cache.listSync()) p.basename(entry.path),
  };

  test('is kept through a restart', () async {
    final account = await add();
    await save(account);
    await restart();
    expect(await find(account), isNotNull);
  });

  test('is the same while it is open', () async {
    final account = await add();
    expect(await store.cache(account.id), same(await store.cache(account.id)));
  });

  test('is cleaned when it is opened', () async {
    final account = await add();
    final file = await save(account);
    final stray = File(p.join(file.parent.path, 'interrupted'))
      ..writeAsBytesSync([1]);
    await restart();
    await store.cache(account.id);
    expect(stray.existsSync(), isFalse);
    expect(file.existsSync(), isTrue);
  });

  test('of two accounts are apart', () async {
    final a = await add('a');
    final b = await add('b');
    final fileOfA = await save(a);
    expect(await find(b), isNull);
    final fileOfB = await save(b);
    expect(fileOfA.parent.path, isNot(fileOfB.parent.path));
    expect(p.isWithin(directories.cache.path, fileOfA.path), isTrue);
  });

  test('is in a folder whose name says nothing', () async {
    final file = await save(await add());
    expect(p.basename(file.parent.path), matches(RegExp(r'^[0-9a-f]{32}$')));
  });

  test('is not there for an account that is not logged in', () async {
    final account = await add();
    await store.logOut(account.id);
    await expectLater(
      store.cache(account.id),
      throwsA(isA<NotLoggedInException>()),
    );
    await expectLater(store.cache('x'), throwsArgumentError);
  });

  group('the key', () {
    String? keyOf(Account account) => secrets.values['files.${account.id}'];

    test('is made with the cache, and stays', () async {
      final account = await add();
      expect(keyOf(account), isNull);
      await store.cache(account.id);
      final key = keyOf(account);
      expect(key, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(key, isNot(secrets.values['key.${account.id}']));
      await restart();
      await store.cache(account.id);
      expect(keyOf(account), key);
    });

    test('is another one for each account', () async {
      final a = await add('a');
      final b = await add('b');
      await store.cache(a.id);
      await store.cache(b.id);
      expect(keyOf(a), isNot(keyOf(b)));
    });

    test('is deleted by logging out, and the next is another', () async {
      final account = await add();
      await save(account);
      final key = keyOf(account);
      await store.logOut(account.id);
      expect(keyOf(account), isNull);
      await add();
      await save(account);
      expect(keyOf(account), isNot(key));
    });

    test('is deleted by removing the account', () async {
      final account = await add();
      await save(account);
      await store.remove(account.id);
      expect(secrets.values.keys, ['key.app']);
    });

    test('is deleted when its account is not there', () async {
      secrets.values['files.unknown'] = 'a' * 64;
      await add();
      await restart();
      expect(secrets.values, isNot(contains('files.unknown')));
    });

    test('is in no file', () async {
      final account = await add();
      await save(account);
      await store.close();
      for (final folder in [directories.cache, directories.databases]) {
        for (final file in folder.listSync(recursive: true).whereType<File>()) {
          final content = latin1.decode(file.readAsBytesSync());
          expect(content, isNot(contains(keyOf(account))));
        }
      }
    });

    test('when lost, the files are deleted, and there is a new one', () async {
      final account = await add();
      await save(account);
      secrets.values.remove('files.${account.id}');
      await restart();
      expect(cached(), isEmpty);
      expect(await find(account), isNull);
      await save(account);
      expect(await find(account), isNotNull);
    });

    test('when it cannot be read, nothing is deleted', () async {
      final account = await add();
      await save(account);
      await restart();
      secrets.failWhen = (operation) => operation.startsWith('read files.');
      await expectLater(
        store.cache(account.id),
        throwsA(isA<SecretStoreException>()),
      );
      secrets.failWhen = null;
      expect(await find(account), isNotNull);
    });

    test('when it cannot be kept, there is no cache', () async {
      final account = await add();
      secrets.failWhen = (operation) => operation.startsWith('write files.');
      await expectLater(
        store.cache(account.id),
        throwsA(isA<SecretStoreException>()),
      );
      expect(cached(), isEmpty);
    });
  });

  group('readable files of an earlier version', () {
    test('are deleted at the first start, of all accounts', () async {
      for (final username in ['a', 'b']) {
        final account = await add(username);
        (await save(account)).writeAsStringSync('readable');
        secrets.values.remove('files.${account.id}');
      }
      await restart();
      expect(cached(), isEmpty);
    });

    test('that cannot be deleted are not used', () async {
      final account = await add();
      final file = await save(account)
        ..writeAsStringSync('readable');
      secrets.values.remove('files.${account.id}');
      final lock = await _Lock.on(file.parent, name: p.basename(file.path));
      addTearDown(lock.release);
      await restart();
      expect(file.existsSync(), isTrue);
      expect(await find(account), isNull);
      await lock.release();
      await restart();
      await store.cache(account.id);
      expect(file.existsSync(), isFalse);
    });
  });

  group('logging out', () {
    test('deletes files and entries of this account only', () async {
      final a = await add('a');
      final b = await add('b');
      await save(a);
      final fileOfB = await save(b);
      await store.logOut(a.id);

      expect(cached(), {p.basename(fileOfB.parent.path)});
      expect(await find(b), isNotNull);

      await add('a');
      final database = await store.database(a.id);
      expect(await database.select(database.cachedFiles).get(), isEmpty);
      expect(await find(a), isNull);
    });

    test('deletes them also when they were not opened', () async {
      final account = await add();
      await save(account);
      await restart();
      await store.logOut(account.id);
      expect(cached(), isEmpty);
      await add();
      expect(await find(account), isNull);
    });

    test('closes the cache, so that nothing is written any more', () async {
      final account = await add();
      final cache = await store.cache(account.id);
      await store.logOut(account.id);
      await expectLater(
        cache.save(_kind, 7, modified: _modified, bytes: Uint8List(1)),
        throwsA(isA<CacheClosedException>()),
      );
      expect(cached(), isEmpty);
    });

    test('does not fail when files cannot be deleted', () async {
      final account = await add();
      final folder = (await save(account)).parent;
      final lock = await _Lock.on(folder);
      addTearDown(lock.release);
      await store.logOut(account.id);
      expect((await store.list()).single.loggedIn, isFalse);
      expect(cached(), hasLength(1));

      await lock.release();
      await restart();
      expect(cached(), isEmpty);
    });
  });

  test('a logout whose token cannot be deleted can be repeated', () async {
    final account = await add();
    await save(account);
    secrets.failWhen = (operation) => operation.startsWith('delete');
    await expectLater(
      store.logOut(account.id),
      throwsA(isA<SecretStoreException>()),
    );
    secrets.failWhen = null;
    await store.logOut(account.id);
    expect(cached(), isEmpty);
  });

  test('removing deletes files', () async {
    final a = await add('a');
    final b = await add('b');
    await save(a);
    final fileOfB = await save(b);
    await store.remove(a.id);
    expect(cached(), {p.basename(fileOfB.parent.path)});
  });

  group('at start', () {
    test('folders of no account, or one logged out, are deleted', () async {
      final a = await add('a');
      final b = await add('b');
      final folderOfA = (await save(a)).parent;
      final folderOfB = (await save(b)).parent;
      await store.logOut(a.id);
      // As if they could not be deleted then.
      folderOfA.createSync(recursive: true);
      Directory(p.join(directories.cache.path, 'unknown')).createSync();
      File(p.join(directories.cache.path, 'unknown', 'x')).createSync();
      await restart();

      expect(cached(), {p.basename(folderOfB.path)});
      expect(await find(b), isNotNull);
    });

    test('a secure storage error deletes nothing', () async {
      final account = await add();
      await save(account);
      await store.close();
      secrets.failWhen = (_) => true;
      await expectLater(open(), throwsA(isA<SecretStoreException>()));
      expect(cached(), hasLength(1));
      secrets.failWhen = null;
      store = await open();
      expect(await find(account), isNotNull);
    });
  });

  group('the provider', () {
    late ProviderContainer container;

    setUp(() async {
      container = ProviderContainer(
        overrides: [
          secretStoreProvider.overrideWithValue(secrets),
          appDirectoriesProvider.overrideWith((ref) async => directories),
        ],
      );
      addTearDown(() async {
        await (await container.read(accountStoreProvider.future)).close();
        container.dispose();
      });
    });

    test('offers another cache after logging out and in again', () async {
      final notifier = container.read(accountsNotifierProvider.notifier);
      Future<String> logIn() async => (await notifier.add(
        serverUrl: Uri.parse('https://docs.example.com'),
        username: 'user',
        token: 'token',
      )).id;

      final id = await logIn();
      final provider = fileCacheProvider(id);
      container.listen(provider, (_, _) {});
      final first = await container.read(provider.future);

      await notifier.logOut(id);
      await expectLater(
        container.read(provider.future),
        throwsA(isA<NotLoggedInException>()),
      );

      await logIn();
      final second = await container.read(provider.future);
      expect(second, isNot(same(first)));
      expect(await second.find(_kind, 7), isNull);
    });
  });
}

/// Keeps a folder from being deleted: on Windows by an open file in it, and
/// elsewhere by making it read-only.
class _Lock {
  _Lock._(this._file, this._folder);

  static Future<_Lock> on(Directory folder, {String name = 'open'}) async {
    folder.createSync(recursive: true);
    final file = await File(p.join(folder.path, name))
        .open(mode: FileMode.append);
    if (!Platform.isWindows) {
      Process.runSync('chmod', ['500', folder.path]);
    }
    return _Lock._(file, folder);
  }

  final RandomAccessFile _file;
  final Directory _folder;
  bool _released = false;

  Future<void> release() async {
    if (_released) return;
    _released = true;
    await _file.close();
    if (!Platform.isWindows && _folder.existsSync()) {
      Process.runSync('chmod', ['700', _folder.path]);
    }
  }
}
