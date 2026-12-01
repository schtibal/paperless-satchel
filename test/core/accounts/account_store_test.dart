import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_protected_key_store.dart';
import '../../support/fake_secret_store.dart';

final _server = Uri.parse('https://docs.example.com');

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

  /// Everything in memory is lost. Secrets and files stay.
  Future<void> restart() async {
    await store.close();
    store = await open();
  }

  Future<Account> add([String username = 'user', String token = 'token']) =>
      store.add(serverUrl: _server, username: username, token: token);

  Set<String> files() => {
    for (final entry in directories.databases.listSync())
      p.basename(entry.path),
  };

  Matcher throwsSecretError() => throwsA(isA<SecretStoreException>());

  /// Makes the app database refuse changes to [table], as a full disk would.
  void refuseChangesTo(String table) {
    final database = sqlite3.open(p.join(directories.databases.path, 'app.db'));
    database.execute('PRAGMA key = "x\'${secrets.values['key.app']}\'"');
    for (final change in ['INSERT', 'UPDATE']) {
      database.execute(
        'CREATE TRIGGER refuse_${table}_$change BEFORE $change ON $table '
        "BEGIN SELECT RAISE(ABORT, 'refused'); END",
      );
    }
    database.close();
  }

  test('settings of the app survive logout, removal and a restart', () async {
    expect(await store.setting('lock'), isNull);
    final account = await add();
    await store.setSetting('lock', 'a');
    await store.setSetting('lock', 'b');
    await store.logOut(account.id);
    await store.remove(account.id);
    await restart();
    expect(await store.setting('lock'), 'b');
    await store.setSetting('lock', null);
    expect(await store.setting('lock'), isNull);
  });

  group('adding', () {
    test('selects the account and survives a restart', () async {
      final account = await add();
      await restart();
      final status = (await store.list()).single;
      expect(status.account, account);
      expect(status.loggedIn, isTrue);
      expect(await store.selectedId(), account.id);
      expect((await store.secrets(account.id)).token, 'token');
    });

    test('the same server and user again keeps the data', () async {
      final account = await add();
      await (await store.database(account.id)).setSetting('sort', 'title');
      expect(await add('user', 'new token'), account);
      expect((await store.secrets(account.id)).token, 'new token');
      expect(await (await store.database(account.id)).setting('sort'), 'title');
      expect(await store.list(), hasLength(1));
    });

    for (final table in ['accounts', 'settings']) {
      test('leaves no secret when "$table" cannot be written', () async {
        final before = secrets.values.keys.toSet();
        refuseChangesTo(table);
        await expectLater(add(), throwsException);
        expect(secrets.values.keys.toSet(), before);
        expect(await store.list(), isEmpty);
      });
    }

    for (final step in ['write key.', 'write token.']) {
      test('leaves no secret when it fails at "$step"', () async {
        final before = secrets.values.keys.toSet();
        secrets.failWhen = (operation) => operation.startsWith(step);
        await expectLater(add(), throwsSecretError());
        expect(secrets.values.keys.toSet(), before);
      });
    }

    test('again puts the earlier token back when it fails', () async {
      final account = await add();
      refuseChangesTo('settings');
      await expectLater(add('user', 'new token'), throwsException);
      expect((await store.secrets(account.id)).token, 'token');
    });

    test('again after a logout leaves no token when it fails', () async {
      final account = await add();
      await store.logOut(account.id);
      refuseChangesTo('settings');
      await expectLater(add('user', 'new token'), throwsException);
      expect((await store.list()).single.loggedIn, isFalse);
      expect((await store.list()).single.loginNumber, 0);
    });

    test('reports the first error when cleaning up fails too', () async {
      secrets.failWhen = (operation) =>
          operation.startsWith('write token.') ||
          operation.startsWith('delete');
      await expectLater(add(), throwsSecretError());
      secrets.failWhen = null;
      await restart();
      expect(secrets.values.keys, ['key.app']);
    });

    for (final step in ['write key.', 'write token.']) {
      test('that fails at "$step" leaves nothing after a restart', () async {
        final before = secrets.values.keys.toSet();
        secrets.failWhen = (operation) => operation.startsWith(step);
        await expectLater(add(), throwsSecretError());
        secrets.failWhen = null;
        await restart();
        expect(await store.list(), isEmpty);
        expect(secrets.values.keys.toSet(), before);
      });
    }
  });

  test('accounts are listed in the order of adding', () async {
    final accounts = [await add('c'), await add('a'), await add('b')];
    expect([for (final s in await store.list()) s.account], accounts);
  });

  test('another account can be selected', () async {
    final first = await add('a');
    await add('b');
    await store.select(first.id);
    await restart();
    expect(await store.selectedId(), first.id);
  });

  test('an unknown account cannot be used', () async {
    await expectLater(store.select('x'), throwsArgumentError);
    await expectLater(store.database('x'), throwsArgumentError);
    await expectLater(store.logOut('x'), throwsArgumentError);
    await expectLater(store.remove('x'), throwsArgumentError);
  });

  group('two accounts', () {
    test('do not see each other', () async {
      final a = await add('a');
      final b = await add('b');
      await (await store.database(a.id)).setSetting('sort', 'title');
      expect(await (await store.database(b.id)).setting('sort'), isNull);
      expect(
        (await store.secrets(a.id)).databaseKey,
        isNot((await store.secrets(b.id)).databaseKey),
      );
    });

    test('a swapped file does not open', () async {
      final a = await add('a');
      final b = await add('b');
      await (await store.database(a.id)).setSetting('sort', 'title');
      await store.close();
      File(p.join(directories.databases.path, '${a.id}.db'))
          .copySync(p.join(directories.databases.path, '${b.id}.db'));
      store = await open();
      await expectLater(
        store.database(b.id),
        throwsA(isA<DatabaseUnreadableException>()),
      );
    });

    test('a swapped file does not open with its own key either', () async {
      final a = await add('a');
      final b = await add('b');
      await (await store.database(a.id)).setSetting('sort', 'title');
      await store.close();
      File(p.join(directories.databases.path, '${a.id}.db'))
          .copySync(p.join(directories.databases.path, '${b.id}.db'));
      secrets.values['key.${b.id}'] = secrets.values['key.${a.id}']!;
      store = await open();
      await expectLater(
        store.database(b.id),
        throwsA(isA<WrongDatabaseOwnerException>()),
      );
    });
  });

  group('logging out', () {
    test('keeps everything but the token', () async {
      final account = await add();
      await (await store.database(account.id)).setSetting('sort', 'title');
      await store.logOut(account.id);
      await restart();

      final status = (await store.list()).single;
      expect(status.account, account);
      expect(status.loggedIn, isFalse);
      expect(secrets.values.keys, isNot(contains('token.${account.id}')));
      expect(secrets.values.values, isNot(contains('token')));

      await add();
      expect(await (await store.database(account.id)).setting('sort'), 'title');
    });

    test('closes the database, and it does not open again', () async {
      final account = await add();
      final database = await store.database(account.id);
      await store.logOut(account.id);
      await expectLater(database.setting('sort'), throwsA(anything));
      await expectLater(
        store.database(account.id),
        throwsA(isA<NotLoggedInException>()),
      );
      await expectLater(
        store.secrets(account.id),
        throwsA(isA<NotLoggedInException>()),
      );
    });

    test('that fails can be repeated', () async {
      final account = await add();
      secrets.failWhen = (operation) => operation.startsWith('delete');
      await expectLater(store.logOut(account.id), throwsSecretError());
      secrets.failWhen = null;
      await store.logOut(account.id);
      expect((await store.list()).single.loggedIn, isFalse);
    });
  });

  group('removing', () {
    test('leaves no file and no secret of the account', () async {
      final before = (files(), secrets.values.keys.toSet());
      final account = await add();
      await (await store.database(account.id)).setSetting('sort', 'title');
      expect(files(), contains('${account.id}.db'));

      await store.remove(account.id);
      expect(await store.list(), isEmpty);
      expect(await store.selectedId(), isNull);
      expect(files(), before.$1);
      expect(secrets.values.keys.toSet(), before.$2);
    });

    test('does not touch another account', () async {
      final a = await add('a');
      final b = await add('b');
      await (await store.database(b.id)).setSetting('sort', 'title');
      await store.remove(a.id);
      expect((await store.list()).single.account, b);
      expect(await (await store.database(b.id)).setting('sort'), 'title');
      expect(await store.selectedId(), b.id);
    });

    test('deletes secrets before files', () async {
      final account = await add();
      await store.database(account.id);
      secrets.failWhen = (operation) => operation == 'delete key.${account.id}';
      await expectLater(store.remove(account.id), throwsSecretError());
      expect(files(), contains('${account.id}.db'));
    });

    for (final step in ['delete token.', 'delete key.']) {
      test('that fails at "$step" is finished at the next start', () async {
        final before = (files(), secrets.values.keys.toSet());
        final account = await add();
        await store.database(account.id);
        secrets.failWhen = (operation) => operation.startsWith(step);
        await expectLater(store.remove(account.id), throwsSecretError());
        expect(await store.list(), isEmpty);
        secrets.failWhen = null;
        await restart();
        expect(files(), before.$1);
        expect(secrets.values.keys.toSet(), before.$2);
      });
    }

    test('that was interrupted does not block adding again', () async {
      final account = await add();
      secrets.failWhen = (operation) => operation.startsWith('delete');
      await expectLater(store.remove(account.id), throwsSecretError());
      secrets.failWhen = null;
      expect((await add()).id, isNot(account.id));
      expect(await store.list(), hasLength(1));
    });
  });

  group('at start', () {
    test('a secure storage error deletes nothing', () async {
      final account = await add();
      await store.database(account.id);
      await store.close();
      final beforeFiles = files();
      final beforeSecrets = Map.of(secrets.values);
      secrets.failWhen = (_) => true;
      await expectLater(open(), throwsSecretError());
      expect(files(), beforeFiles);
      expect(secrets.values, beforeSecrets);
      secrets.failWhen = null;
      store = await open();
      expect(await store.list(), hasLength(1));
    });

    test('a missing app key is an error that deletes nothing', () async {
      await add();
      await store.close();
      final key = secrets.values.remove('key.app')!;
      final beforeFiles = files();
      final beforeSecrets = Map.of(secrets.values);
      await expectLater(open(), throwsA(isA<DatabaseKeyMissingException>()));
      expect(files(), beforeFiles);
      expect(secrets.values, beforeSecrets);
      secrets.values['key.app'] = key;
      store = await open();
      expect(await store.list(), hasLength(1));
    });

    test('a missing account key is an error that deletes nothing', () async {
      final account = await add();
      await store.database(account.id);
      await store.close();
      secrets.values.remove('key.${account.id}');
      store = await open();
      await expectLater(
        store.database(account.id),
        throwsA(isA<DatabaseKeyMissingException>()),
      );
      expect(files(), contains('${account.id}.db'));
      expect(await store.list(), hasLength(1));
    });

    test('a file without an account stays, with its key', () async {
      await store.close();
      File(p.join(directories.databases.path, 'lost.db')).writeAsStringSync('');
      secrets.values['key.lost'] = 'key';
      store = await open();
      expect(files(), contains('lost.db'));
      expect(secrets.values, contains('key.lost'));
    });

    test('secrets of an earlier install are deleted', () async {
      await add();
      await store.close();
      directories.databases.deleteSync(recursive: true);
      store = await open();
      expect(secrets.values.keys, ['key.app']);
      expect(await store.list(), isEmpty);
    });
  });

  test('operations run one at a time', () async {
    final account = await add();
    final opening = store.database(account.id);
    final loggingOut = store.logOut(account.id);
    final database = await opening;
    await loggingOut;
    await expectLater(database.setting('sort'), throwsA(anything));
  });

  test('tokens are not in any file', () async {
    final account = await add('user', 'a-very-secret-token');
    await (await store.database(account.id)).setSetting('sort', 'title');
    await store.close();
    for (final entry in directories.databases.listSync().whereType<File>()) {
      final text = String.fromCharCodes(entry.readAsBytesSync());
      expect(text, isNot(contains('a-very-secret-token')));
    }
    store = await open();
  });
}
