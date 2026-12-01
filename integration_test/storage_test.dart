// Uses the device's real secure storage, and deletes every account in the app
// it runs in. Run by hand, on an emulator that holds nothing of value:
// flutter test integration_test/storage_test.dart -d <device>
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/lock/auth_prompts.dart';
import 'package:paperless_satchel/core/lock/auth_texts.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/core/storage/protected_key_store.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('accounts are kept, logged out and removed', (tester) async {
    await tester.runAsync(() async {
      final secrets = DeviceSecretStore();
      final protected = DeviceProtectedKeyStore(
        auth: LocalDeviceAuth(),
        prompts: AuthPrompts(),
        texts: deviceAuthTexts,
      );
      final directories = await AppDirectories.ofDevice();
      Future<AccountStore> open() => AccountStore.open(
        secrets: secrets,
        protectedKeys: protected,
        directories: directories,
      );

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
      final saved = Uint8List.fromList([
        for (var i = 0; i < 9999; i++) i % 256,
      ]);
      final modified = DateTime.utc(2026, 12);
      await (await store.cache(account.id))
          .save(CachedKind.document, 7, modified: modified, bytes: saved);
      await store.close();

      // Nothing on the device is the content, not even a part of it.
      final files = directories.cache
          .listSync(recursive: true)
          .whereType<File>();
      expect(files, isNotEmpty);
      for (final file in files) {
        final content = latin1.decode(file.readAsBytesSync());
        expect(content, isNot(contains(latin1.decode(saved.sublist(0, 256)))));
      }

      store = await open();
      final found = await (await store.cache(account.id))
          .find(CachedKind.document, 7);
      expect(found!.bytes, saved);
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
