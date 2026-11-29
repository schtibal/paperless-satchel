import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_secret_store.dart';

final _server = Uri.parse('https://docs.example.com');

void main() {
  late FakeSecretStore secrets;
  late AppDirectories directories;
  late ProviderContainer container;

  ProviderContainer start() => ProviderContainer(
    overrides: [
      secretStoreProvider.overrideWithValue(secrets),
      appDirectoriesProvider.overrideWith((ref) async => directories),
    ],
  );

  /// Waits for files to close, which disposing a container does not.
  Future<void> stop() async {
    if (container.read(accountStoreProvider).value case final store?) {
      await store.close();
    }
    container.dispose();
  }

  setUp(() {
    directories = fakeAppDirectories();
    secrets = FakeSecretStore();
    container = start();
    addTearDown(stop);
  });

  AccountsNotifier notifier() =>
      container.read(accountsNotifierProvider.notifier);

  Future<AccountsState> state() =>
      container.read(accountsNotifierProvider.future);

  Future<String> add([String username = 'user']) async {
    final account = await notifier().add(
      serverUrl: _server,
      username: username,
      token: 'token',
    );
    return account.id;
  }

  test('there are no accounts at first', () async {
    expect((await state()).accounts, isEmpty);
    expect((await state()).selected, isNull);
  });

  test('two accounts survive a restart', () async {
    final a = await add('a');
    final b = await add('b');
    await notifier().select(a);
    await stop();
    container = start();
    final restored = await state();
    expect([for (final s in restored.accounts) s.account.id], [a, b]);
    expect(restored.selected?.account.id, a);
  });

  test('logging out keeps the account and closes its database', () async {
    final id = await add();
    final provider = accountDatabaseProvider(id);
    container.listen(provider, (_, _) {});
    final database = await container.read(provider.future);
    await database.setSetting('sort', 'title');

    await notifier().logOut(id);
    expect((await state()).selected?.account.serverUrl, _server);
    expect((await state()).selected?.loggedIn, isFalse);
    await expectLater(
      container.read(provider.future),
      throwsA(isA<NotLoggedInException>()),
    );

    await add();
    final again = await container.read(provider.future);
    expect(await again.setting('sort'), 'title');
  });

  test('removing an account leaves the other', () async {
    final a = await add('a');
    final b = await add('b');
    await notifier().remove(a);
    expect((await state()).accounts.single.account.id, b);
    await expectLater(
      container.read(accountDatabaseProvider(a).future),
      throwsA(isA<NotLoggedInException>()),
    );
  });

  test('a failure is thrown, and the state stays right', () async {
    final id = await add();
    secrets.failWhen = (operation) => operation.startsWith('delete');
    await expectLater(
      notifier().logOut(id),
      throwsA(isA<SecretStoreException>()),
    );
    secrets.failWhen = null;
    expect((await state()).selected?.loggedIn, isTrue);
  });

  test('the text of the state names no server or user', () async {
    await add('somebody');
    expect(
      '${await state()} ${(await state()).accounts}',
      allOf(isNot(contains('somebody')), isNot(contains('docs.example.com'))),
    );
  });
}
