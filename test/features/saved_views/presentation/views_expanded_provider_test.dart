import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/features/saved_views/presentation/views_expanded_provider.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_secret_store.dart';

void main() {
  late FakeSecretStore secrets;
  late AppDirectories directories;
  late ProviderContainer container;

  Future<bool> expanded() =>
      container.read(viewsExpandedNotifierProvider.future);

  ViewsExpandedNotifier notifier() =>
      container.read(viewsExpandedNotifierProvider.notifier);

  void start() {
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async => directories),
      ],
    );
    container.listen(viewsExpandedNotifierProvider, (_, _) {});
  }

  Future<void> stop() async {
    if (container.read(accountStoreProvider).value case final store?) {
      await store.close();
    }
    container.dispose();
  }

  setUp(() {
    secrets = FakeSecretStore();
    directories = fakeAppDirectories();
    addTearDown(stop);
    start();
  });

  test('is expanded at first', () async {
    expect(await expanded(), isTrue);
  });

  test('a toggle holds at once, and after a restart', () async {
    await expanded();
    final saving = notifier().toggle();
    expect(container.read(viewsExpandedNotifierProvider).value, isFalse);
    await saving;

    await stop();
    start();
    expect(await expanded(), isFalse);

    await notifier().toggle();
    await stop();
    start();
    expect(await expanded(), isTrue);
  });

  test('is expanded when the store fails', () async {
    container.dispose();
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        accountStoreProvider.overrideWith((ref) => throw StateError('broken')),
      ],
    );
    container.listen(viewsExpandedNotifierProvider, (_, _) {});
    expect(await expanded(), isTrue);
    await notifier().toggle();
    expect(container.read(viewsExpandedNotifierProvider).value, isFalse);
  });
}
