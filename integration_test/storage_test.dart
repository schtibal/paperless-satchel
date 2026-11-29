// Uses the device's real secure storage, and deletes every account in the app
// it runs in. Run by hand, on an emulator that holds nothing of value:
// flutter test integration_test/storage_test.dart -d <device>
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('accounts are kept, logged out and removed', (tester) async {
    await tester.runAsync(() async {
      final secrets = DeviceSecretStore();
      final directories = await AppDirectories.ofDevice();
      Future<AccountStore> open() =>
          AccountStore.open(secrets: secrets, directories: directories);

      var store = await open();
      for (final status in await store.list()) {
        await store.remove(status.account.id);
      }
      final account = await store.add(
        serverUrl: Uri.parse('https://docs.example.com'),
        username: 'user',
        token: 'token',
      );
      await (await store.database(account.id)).setSetting('sort', 'title');
      await store.close();

      store = await open();
      expect((await store.secrets(account.id)).token, 'token');
      expect(await (await store.database(account.id)).setting('sort'), 'title');

      await store.logOut(account.id);
      expect((await store.list()).single.loggedIn, isFalse);

      await store.remove(account.id);
      expect(await store.list(), isEmpty);
      expect(await secrets.names(), {'key.app'});
      await store.close();
    });
  });
}
