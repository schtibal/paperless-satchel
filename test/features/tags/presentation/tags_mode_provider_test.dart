import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/features/tags/domain/tags_mode.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_mode_provider.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_secret_store.dart';

void main() {
  late FakeSecretStore secrets;
  late AppDirectories directories;
  late ProviderContainer container;

  Future<TagsMode> mode() => container.read(tagsModeNotifierProvider.future);

  Future<void> choose(TagsMode mode) =>
      container.read(tagsModeNotifierProvider.notifier).choose(mode);

  void start() {
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async => directories),
      ],
    );
    container.listen(tagsModeNotifierProvider, (_, _) {});
  }

  Future<void> stop() async {
    if (container.read(accountStoreProvider).value case final store?) {
      await store.close();
    }
    container.dispose();
  }

  Future<void> restart() async {
    await stop();
    start();
  }

  setUp(() {
    secrets = FakeSecretStore();
    directories = fakeAppDirectories();
    addTearDown(stop);
    start();
  });

  test('is the list at first', () async {
    expect(await mode(), TagsMode.list);
  });

  test('a choice holds at once, and after a restart', () async {
    await mode();
    final saved = choose(TagsMode.cloud);
    expect(container.read(tagsModeNotifierProvider).value, TagsMode.cloud);
    await saved;
    await restart();
    expect(await mode(), TagsMode.cloud);
    await choose(TagsMode.list);
    await restart();
    expect(await mode(), TagsMode.list);
  });

  test('what a newer app has stored is the list', () async {
    final store = await container.read(accountStoreProvider.future);
    await store.setSetting('tags_mode', 'of a newer app');
    await restart();
    expect(await mode(), TagsMode.list);
  });

  test('is the list when storage fails, and can still be chosen', () async {
    await stop();
    secrets.failWhen = (_) => true;
    start();
    expect(await mode(), TagsMode.list);
    final saved = choose(TagsMode.cloud);
    await expectLater(saved, throwsA(isA<Exception>()));
    expect(container.read(tagsModeNotifierProvider).value, TagsMode.cloud);
  });
}
