import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_provider.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_secret_store.dart';

void main() {
  late FakeSecretStore secrets;
  late AppDirectories directories;
  late ProviderContainer container;

  Future<ChosenViews> views() =>
      container.read(documentsViewNotifierProvider.future);

  ChosenViews? current() => container.read(documentsViewNotifierProvider).value;

  DocumentsViewNotifier notifier() =>
      container.read(documentsViewNotifierProvider.notifier);

  void start() {
    container = ProviderContainer(
      retry: noRetry,
      overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async => directories),
      ],
    );
    container.listen(documentsViewNotifierProvider, (_, _) {});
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

  test('there is none at first', () async {
    expect(await views(), const ChosenViews());
  });

  test('a choice holds at once, and after a restart', () async {
    await views();
    final saved = notifier().choose(DocumentsView.list, landscape: false);
    expect(current(), const ChosenViews(portrait: DocumentsView.list));
    await saved;
    await restart();
    expect(await views(), const ChosenViews(portrait: DocumentsView.list));
  });

  test('each orientation has its own', () async {
    await views();
    await notifier().choose(DocumentsView.list, landscape: false);
    await notifier().choose(DocumentsView.compact, landscape: true);
    await notifier().choose(DocumentsView.thumbnails, landscape: false);
    await restart();
    expect(
      await views(),
      const ChosenViews(
        portrait: DocumentsView.thumbnails,
        landscape: DocumentsView.compact,
      ),
    );
  });

  test('is kept when the account is logged out and removed', () async {
    await views();
    await notifier().choose(DocumentsView.list, landscape: true);
    final accounts = container.read(accountsNotifierProvider.notifier);
    final account = await accounts.add(
      serverUrl: Uri.parse('https://docs.example.com'),
      username: 'user',
      token: 'token',
    );
    await accounts.logOut(account.id);
    await accounts.remove(account.id);
    await restart();
    expect(await views(), const ChosenViews(landscape: DocumentsView.list));
  });

  test('what a newer app has stored is no choice', () async {
    final store = await container.read(accountStoreProvider.future);
    await store.setSetting('documents_view_portrait', 'of a newer app');
    await store.setSetting('documents_view_landscape', 'list');
    await restart();
    expect(await views(), const ChosenViews(landscape: DocumentsView.list));
  });

  test('is none when storage fails, and can still be chosen', () async {
    await stop();
    secrets.failWhen = (_) => true;
    start();
    expect(await views(), const ChosenViews());
    final saved = notifier().choose(DocumentsView.list, landscape: false);
    await expectLater(saved, throwsA(isA<Exception>()));
    expect(current(), const ChosenViews(portrait: DocumentsView.list));
  });

  test('storage that is closed fails like any other', () async {
    await views();
    await (await container.read(accountStoreProvider.future)).close();
    final saved = notifier().choose(DocumentsView.list, landscape: false);
    await expectLater(saved, throwsA(anything));
    expect(current(), const ChosenViews(portrait: DocumentsView.list));
  });
}
