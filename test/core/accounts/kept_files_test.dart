import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_protected_key_store.dart';
import '../../support/fake_secret_store.dart';

const _kind = CachedKind.document;

final _modified = DateTime.utc(2026, 11, 30);

/// Cached files that are kept at logout.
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

  Future<Account> logIn([String username = 'user']) => store.add(
    serverUrl: Uri.parse('https://docs.example.com'),
    username: username,
    token: 'token',
  );

  Future<void> save(Account account) async {
    final cache = await store.cache(account.id);
    await cache.save(
      _kind,
      7,
      modified: _modified,
      bytes: Uint8List.fromList([1, 2]),
    );
  }

  Future<List<int>?> find(Account account) async =>
      (await (await store.cache(account.id)).find(_kind, 7))?.bytes;

  Future<bool> isLoggedIn() async => (await store.list()).first.loggedIn;

  /// The folders of accounts in the cache.
  Set<String> cached() => {
    if (directories.cache.existsSync())
      for (final entry in directories.cache.listSync()) p.basename(entry.path),
  };

  /// The kinds of secrets in ordinary secure storage.
  Set<String> kinds() => {
    for (final name in secrets.values.keys) name.split('.').first,
  };

  Matcher throwsSecretError() => throwsA(isA<SecretStoreException>());

  test('the key moves to protected storage, and the files stay', () async {
    final account = await logIn();
    await save(account);
    final key = secrets.values['files.${account.id}'];
    await store.logOut(account.id, keepFiles: true);

    expect(await isLoggedIn(), isFalse);
    expect(protected.values, {'files.${account.id}': key});
    expect(kinds(), {'key'});
    expect(cached(), {account.id});
    await restart();
    expect(kinds(), {'key'});
    expect(cached(), {account.id});
  });

  test('they cannot be had while logged out', () async {
    final account = await logIn();
    await save(account);
    await store.logOut(account.id, keepFiles: true);
    await expectLater(
      store.cache(account.id),
      throwsA(isA<NotLoggedInException>()),
    );
  });

  for (final restarting in [false, true]) {
    test('the next login gets them back, restarted: $restarting', () async {
      final account = await logIn();
      await save(account);
      final key = secrets.values['files.${account.id}'];
      await store.logOut(account.id, keepFiles: true);
      if (restarting) await restart();
      expect(await logIn(), account);

      expect(await find(account), [1, 2]);
      expect(secrets.values['files.${account.id}'], key);
      expect(protected.values, isEmpty);
      expect(protected.prompts, [
        'write files.${account.id}',
        'read files.${account.id}',
      ]);
      await restart();
      expect(await find(account), [1, 2]);
      expect(protected.prompts, hasLength(2));
    });
  }

  test('they can be kept again, or deleted', () async {
    final account = await logIn();
    await save(account);
    for (var i = 0; i < 2; i++) {
      await store.logOut(account.id, keepFiles: true);
      await logIn();
      expect(await find(account), [1, 2]);
    }
    await store.logOut(account.id);
    expect(cached(), isEmpty);
    expect(kinds(), {'key'});
    expect(protected.values, isEmpty);
  });

  test('logging in without kept files does not prompt', () async {
    final account = await logIn();
    await save(account);
    await store.logOut(account.id);
    await logIn();
    await logIn('other');
    expect(protected.prompts, isEmpty);
  });

  test('without any files, nothing is kept, and nothing prompts', () async {
    final account = await logIn();
    await store.logOut(account.id, keepFiles: true);
    await logIn();
    expect(await find(account), isNull);
    expect(protected.prompts, isEmpty);
  });

  test('other accounts are left alone', () async {
    final a = await logIn('a');
    final b = await logIn('b');
    await save(a);
    await save(b);
    await store.logOut(b.id, keepFiles: true);
    expect(await find(a), [1, 2]);
    await store.logOut(a.id);
    expect(cached(), {b.id});
    await logIn('b');
    expect(await find(b), [1, 2]);
  });

  group('cancelling', () {
    test('at the logout changes nothing', () async {
      final account = await logIn();
      await save(account);
      protected.failWhen = (operation) => operation.startsWith('write');
      await expectLater(
        store.logOut(account.id, keepFiles: true),
        throwsSecretError(),
      );
      expect(await isLoggedIn(), isTrue);
      expect(await find(account), [1, 2]);
      await restart();
      expect(await find(account), [1, 2]);
    });

    test('at the login deletes the files, and logs in', () async {
      final account = await logIn();
      await save(account);
      await store.logOut(account.id, keepFiles: true);
      protected.failWhen = (operation) => operation.startsWith('read');
      await logIn();

      expect(await isLoggedIn(), isTrue);
      expect(cached(), isEmpty);
      expect(protected.values, isEmpty);
      expect(await find(account), isNull);
      await save(account);
      expect(await find(account), [1, 2]);
      await store.logOut(account.id);
      await logIn();
      expect(protected.prompts, hasLength(2));
    });
  });

  test('a key that the system has destroyed deletes the files', () async {
    final account = await logIn();
    await save(account);
    await store.logOut(account.id, keepFiles: true);
    protected.values.clear();
    await logIn();
    expect(cached(), isEmpty);
    expect(await find(account), isNull);
  });

  test('files that the system has deleted do not matter', () async {
    final account = await logIn();
    await save(account);
    await store.logOut(account.id, keepFiles: true);
    directories.cache.deleteSync(recursive: true);
    await restart();
    await logIn();
    expect(await find(account), isNull);
  });

  test('a login that cannot be stored can be repeated', () async {
    final account = await logIn();
    await save(account);
    await store.logOut(account.id, keepFiles: true);
    secrets.failWhen = (operation) => operation.startsWith('write token.');
    await expectLater(logIn(), throwsSecretError());
    expect(kinds(), {'key'});

    secrets.failWhen = null;
    await logIn();
    expect(await find(account), [1, 2]);
  });

  group('removing the account', () {
    test('deletes files and key without a prompt', () async {
      final account = await logIn();
      await save(account);
      await store.logOut(account.id, keepFiles: true);
      protected.prompts.clear();
      await store.remove(account.id);
      expect(cached(), isEmpty);
      expect(protected.values, isEmpty);
      expect(protected.prompts, isEmpty);
      await restart();
      expect(cached(), isEmpty);
    });

    test('works when the protected key cannot be deleted', () async {
      final account = await logIn();
      await save(account);
      await store.logOut(account.id, keepFiles: true);
      protected.failWhen = (_) => true;
      await store.remove(account.id);
      expect(await store.list(), isEmpty);
      expect(cached(), isEmpty);
    });
  });

  group('interrupted', () {
    test('before it is noted that files are kept', () async {
      final account = await logIn();
      await save(account);
      final database = sqlite3.open(
        p.join(directories.databases.path, 'app.db'),
      );
      database.execute('PRAGMA key = "x\'${secrets.values['key.app']}\'"');
      database.execute(
        'CREATE TRIGGER refuse BEFORE INSERT ON settings '
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      );
      database.close();
      await expectLater(
        store.logOut(account.id, keepFiles: true),
        throwsException,
      );
      expect(await isLoggedIn(), isTrue);
      expect(await find(account), [1, 2]);
    });

    test('before the token is deleted', () async {
      final account = await logIn();
      await save(account);
      secrets.failWhen = (operation) => operation.startsWith('delete token.');
      await expectLater(
        store.logOut(account.id, keepFiles: true),
        throwsSecretError(),
      );
      secrets.failWhen = null;
      expect(await isLoggedIn(), isTrue);
      expect(await find(account), [1, 2]);

      await restart();
      expect(await find(account), [1, 2]);
      expect(protected.values, isEmpty);
      await store.logOut(account.id);
      expect(cached(), isEmpty);
    });

    test('before the key is deleted, and started again', () async {
      final account = await logIn();
      await save(account);
      secrets.failWhen = (operation) => operation.startsWith('delete files.');
      await expectLater(
        store.logOut(account.id, keepFiles: true),
        throwsSecretError(),
      );
      secrets.failWhen = null;
      expect(await isLoggedIn(), isFalse);

      await restart();
      expect(kinds(), {'key'});
      expect(cached(), {account.id});
      await logIn();
      expect(await find(account), [1, 2]);
    });

    test('before the key is deleted, and logged in again', () async {
      final account = await logIn();
      await save(account);
      secrets.failWhen = (operation) => operation.startsWith('delete files.');
      await expectLater(
        store.logOut(account.id, keepFiles: true),
        throwsSecretError(),
      );
      secrets.failWhen = null;
      protected.prompts.clear();
      await logIn();
      expect(await find(account), [1, 2]);
      expect(protected.prompts, isEmpty);
      expect(protected.values, isEmpty);
    });
  });

  test('a lost token is as after a logout without keeping', () async {
    final account = await logIn();
    await save(account);
    secrets.values.remove('token.${account.id}');
    await restart();
    expect(kinds(), {'key'});
    expect(cached(), isEmpty);
  });
}
