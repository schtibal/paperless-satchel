import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/lock/auth_prompts.dart';
import 'package:paperless_satchel/core/lock/auth_texts.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/file_cache.dart';
import 'package:paperless_satchel/core/storage/protected_key_store.dart';
import 'package:paperless_satchel/core/storage/secret_store.dart';

final secretStoreProvider = Provider<SecretStore>((ref) => DeviceSecretStore());

final protectedKeyStoreProvider = Provider<ProtectedKeyStore>(
  (ref) => DeviceProtectedKeyStore(
    auth: ref.watch(deviceAuthProvider),
    prompts: ref.watch(authPromptsProvider),
    texts: deviceAuthTexts,
  ),
);

/// Whether cached files can be kept at logout.
final keepFilesAvailableProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(protectedKeyStoreProvider).isAvailable(),
  retry: noRetry,
);

final appDirectoriesProvider = FutureProvider<AppDirectories>(
  (ref) => AppDirectories.ofDevice(),
  retry: noRetry,
);

final accountStoreProvider = FutureProvider<AccountStore>((ref) async {
  final store = await AccountStore.open(
    secrets: ref.watch(secretStoreProvider),
    protectedKeys: ref.watch(protectedKeyStoreProvider),
    directories: await ref.watch(appDirectoriesProvider.future),
  );
  ref.onDispose(store.close);
  return store;
}, retry: noRetry);

class AccountsState extends Equatable {
  const AccountsState({required this.accounts, required this.selectedId});

  final List<AccountStatus> accounts;
  final String? selectedId;

  /// The account in use. It may have to log in again.
  AccountStatus? get selected => byId(selectedId);

  AccountStatus? byId(String? id) {
    for (final status in accounts) {
      if (status.account.id == id) return status;
    }
    return null;
  }

  @override
  List<Object?> get props => [accounts, selectedId];

  // Addresses and usernames stay out of logs.
  @override
  bool get stringify => false;
}

final accountsNotifierProvider =
    AsyncNotifierProvider<AccountsNotifier, AccountsState>(
      AccountsNotifier.new,
      retry: noRetry,
    );

class AccountsNotifier extends AsyncNotifier<AccountsState> {
  @override
  Future<AccountsState> build() async =>
      _load(await ref.watch(accountStoreProvider.future));

  Future<Account> add({
    required Uri serverUrl,
    required String username,
    required String token,
  }) => _change(
    (store) =>
        store.add(serverUrl: serverUrl, username: username, token: token),
  );

  Future<void> select(String id) => _change((store) => store.select(id));

  /// Keeping files prompts. The account stays logged in when that fails.
  Future<void> logOut(String id, {bool keepFiles = false}) =>
      _change((store) => store.logOut(id, keepFiles: keepFiles));

  Future<void> remove(String id) => _change((store) => store.remove(id));

  /// Shows what is stored afterwards, also when [action] fails half way.
  Future<T> _change<T>(Future<T> Function(AccountStore store) action) async {
    final store = await ref.read(accountStoreProvider.future);
    try {
      return await action(store);
    } finally {
      state = await AsyncValue.guard(() => _load(store));
    }
  }

  Future<AccountsState> _load(AccountStore store) async => AccountsState(
    accounts: await store.list(),
    selectedId: await store.selectedId(),
  );
}

/// The database of the account with an ID. An error while it is logged out.
final accountDatabaseProvider = FutureProvider.family<AccountDatabase, String>((
  ref,
  id,
) async {
  // Not selectAsync, which reports a change only later. Until then, this would
  // still offer a database that has been closed.
  ref.watch(
    accountsNotifierProvider.select((state) => state.value?.byId(id)?.loggedIn),
  );
  final state = await ref.read(accountsNotifierProvider.future);
  if (!(state.byId(id)?.loggedIn ?? false)) throw const NotLoggedInException();
  final store = await ref.watch(accountStoreProvider.future);
  return store.database(id);
}, retry: noRetry);

/// The cached files of the account with an ID. An error while it is logged out.
final fileCacheProvider = FutureProvider.family<FileCache, String>((
  ref,
  id,
) async {
  // Opened and closed with it.
  await ref.watch(accountDatabaseProvider(id).future);
  final store = await ref.watch(accountStoreProvider.future);
  return store.cache(id);
}, retry: noRetry);
