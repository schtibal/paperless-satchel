import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_secret_store.dart';

void main() {
  late FakeSecretStore secrets;
  late AppDirectories directories;
  late ProviderContainer container;

  /// Throws when it returns an error for the account.
  Object? Function(String id)? databaseError;

  ProviderContainer start() {
    final container = ProviderContainer(
      overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async => directories),
        accountDatabaseProvider.overrideWith((ref, id) async {
          if (databaseError?.call(id) case final error?) {
            return Future.error(error);
          }
          final store = await ref.watch(accountStoreProvider.future);
          return store.database(id);
        }),
      ],
    );
    container.listen(startNotifierProvider, (_, _) {});
    return container;
  }

  Future<void> stop() async {
    try {
      // It may still be opening.
      await (await container.read(accountStoreProvider.future)).close();
    } on Exception {
      // It did not open.
    }
    container.dispose();
  }

  setUp(() {
    directories = fakeAppDirectories();
    secrets = FakeSecretStore();
    databaseError = null;
    container = start();
    addTearDown(stop);
  });

  StartState now() => container.read(startNotifierProvider);

  /// The state once nothing loads any more.
  Future<StartState> settled() async {
    final done = Completer<StartState>();
    final listener = container.listen(startNotifierProvider, (_, state) {
      if (state is! StartLoading && !done.isCompleted) done.complete(state);
    }, fireImmediately: true);
    final state = await done.future.timeout(const Duration(seconds: 10));
    listener.close();
    return state;
  }

  AccountsNotifier accounts() =>
      container.read(accountsNotifierProvider.notifier);

  Future<Account> add([String username = 'user', String token = 'token']) =>
      accounts().add(
        serverUrl: Uri.parse('https://docs.example.com'),
        username: username,
        token: token,
      );

  test('it loads at first', () {
    expect(now(), const StartLoading());
  });

  test('without accounts, a login is needed', () async {
    expect(await settled(), const LoginNeeded(null));
  });

  test('after a login, the account is logged in', () async {
    final account = await add();
    expect(await settled(), LoggedIn(account));
  });

  test('its database is open then, and loading until then', () async {
    final account = await add();
    expect(now(), const StartLoading());
    await settled();
    expect(
      container.read(accountDatabaseProvider(account.id)).hasValue,
      isTrue,
    );
  });

  test('logging out asks for a login to the same account', () async {
    final account = await add();
    await settled();
    await accounts().logOut(account.id);
    expect(await settled(), LoginNeeded(account));
  });

  test('a restart keeps a login, and a logout', () async {
    final account = await add();
    await settled();
    await stop();
    container = start();
    expect(now(), const StartLoading());
    expect(await settled(), LoggedIn(account));

    await accounts().logOut(account.id);
    await stop();
    container = start();
    expect(await settled(), LoginNeeded(account));
  });

  test('switching changes the account', () async {
    final a = await add('a');
    final b = await add('b');
    expect(await settled(), LoggedIn(b));
    await accounts().select(a.id);
    expect(await settled(), LoggedIn(a));
  });

  test('what happens to another account changes nothing', () async {
    final a = await add('a');
    final b = await add('b');
    await settled();
    final states = <StartState>[];
    container.listen(startNotifierProvider, (_, state) => states.add(state));
    await accounts().logOut(a.id);
    await accounts().remove(a.id);
    await pumpEventQueue();
    expect(states, isEmpty);
    expect(now(), LoggedIn(b));
  });

  test('removing the account asks for a login, without an account', () async {
    await add('a');
    final b = await add('b');
    await settled();
    await accounts().remove(b.id);
    expect(await settled(), const LoginNeeded(null));
  });

  test('a refused token asks for a login until there is one', () async {
    final account = await add();
    await settled();
    final status = (await container.read(accountsNotifierProvider.future))
        .selected!;
    container
        .read(refusedTokensNotifierProvider.notifier)
        .report(account.id, status.loginNumber);
    expect(await settled(), LoginNeeded(account));

    await add();
    expect(await settled(), LoggedIn(account));
  });

  test('a refused token of another account changes nothing', () async {
    final a = await add('a');
    final b = await add('b');
    await settled();
    container.read(refusedTokensNotifierProvider.notifier).report(a.id, 1);
    await pumpEventQueue();
    expect(now(), LoggedIn(b));
  });

  group('when secure storage fails', () {
    setUp(() async {
      await stop();
      secrets.failWhen = (_) => true;
      container = start();
    });

    test('it is an error, and not a login', () async {
      expect(await settled(), const StorageFailed(updateNeeded: false));
    });

    test('a retry opens it again', () async {
      await settled();
      container.read(startNotifierProvider.notifier).retry();
      expect(now(), const StartLoading());
      expect(await settled(), const StorageFailed(updateNeeded: false));

      secrets.failWhen = null;
      container.read(startNotifierProvider.notifier).retry();
      expect(await settled(), const LoginNeeded(null));
    });
  });

  test('a retry asks for the folders again', () async {
    await stop();
    var fails = true;
    container = ProviderContainer(
      overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async {
          if (fails) throw const FormatException();
          return directories;
        }),
      ],
    );
    container.listen(startNotifierProvider, (_, _) {});
    expect(await settled(), const StorageFailed(updateNeeded: false));

    fails = false;
    container.read(startNotifierProvider.notifier).retry();
    expect(now(), const StartLoading());
    expect(await settled(), const LoginNeeded(null));
  });

  test('a list of accounts that cannot be read is an error', () async {
    final account = await add();
    await settled();
    secrets.failWhen = (operation) => operation.startsWith('read');
    await accounts().select(account.id);
    expect(await settled(), const StorageFailed(updateNeeded: false));

    secrets.failWhen = null;
    container.read(startNotifierProvider.notifier).retry();
    expect(await settled(), LoggedIn(account));
  });

  for (final (error, updateNeeded) in [
    (const DatabaseUnreadableException(), false),
    (const DatabaseKeyMissingException(), false),
    (const SecretStoreException('x'), false),
    (const DatabaseTooNewException(), true),
  ]) {
    test('a database that gives $error is an error', () async {
      databaseError = (_) => error;
      final account = await add();
      expect(await settled(), StorageFailed(updateNeeded: updateNeeded));

      databaseError = null;
      container.read(startNotifierProvider.notifier).retry();
      expect(await settled(), LoggedIn(account));
    });
  }

  test('an app database of a newer app needs an update', () async {
    await stop();
    container = ProviderContainer(
      overrides: [
        accountStoreProvider.overrideWith(
          (ref) async => throw const DatabaseTooNewException(),
        ),
      ],
    );
    container.listen(startNotifierProvider, (_, _) {});
    expect(await settled(), const StorageFailed(updateNeeded: true));
  });

  test('switching leaves an account whose database does not open', () async {
    databaseError = (_) => const DatabaseTooNewException();
    final a = await add('a');
    await settled();
    databaseError = null;
    final b = await add('b');
    expect(await settled(), LoggedIn(b));
    await accounts().select(a.id);
    expect(await settled(), const StorageFailed(updateNeeded: true));
    await accounts().select(b.id);
    expect(await settled(), LoggedIn(b));
  });

  test('a logged-out account with such a database asks for a login', () async {
    databaseError = (_) => const DatabaseUnreadableException();
    final account = await add();
    await settled();
    await accounts().logOut(account.id);
    expect(await settled(), LoginNeeded(account));
  });

  test('the text of a state names no server or user', () async {
    final account = await add('somebody');
    for (final state in [LoggedIn(account), LoginNeeded(account)]) {
      expect(
        '$state',
        allOf(isNot(contains('somebody')), isNot(contains('example.com'))),
      );
    }
  });
}
