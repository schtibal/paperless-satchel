import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';

/// What the app can show.
sealed class StartState extends Equatable {
  const StartState();

  @override
  List<Object?> get props => [];

  // Addresses and usernames stay out of logs.
  @override
  bool get stringify => false;
}

class StartLoading extends StartState {
  const StartLoading();
}

/// The user has to log in.
class LoginNeeded extends StartState {
  const LoginNeeded(this.account);

  /// The account to log in to again, if one is selected.
  final Account? account;

  @override
  List<Object?> get props => [account];
}

/// The app database, or that of the selected account, does not open.
class StorageFailed extends StartState {
  const StorageFailed({required this.updateNeeded});

  /// Only a newer version of the app can open it.
  final bool updateNeeded;

  @override
  List<Object?> get props => [updateNeeded];
}

/// The account is logged in, and its database is open.
class LoggedIn extends StartState {
  const LoggedIn(this.account);

  final Account account;

  @override
  List<Object?> get props => [account];
}

final startNotifierProvider = NotifierProvider<StartNotifier, StartState>(
  StartNotifier.new,
);

class StartNotifier extends Notifier<StartState> {
  @override
  StartState build() {
    final accounts = ref.watch(accountsNotifierProvider);
    if (accounts.isLoading) return const StartLoading();
    if (accounts.error case final error?) return _failed(error);

    final status = accounts.requireValue.selected;
    if (status == null) return const LoginNeeded(null);
    final account = status.account;
    if (!status.loggedIn || ref.watch(tokenRefusedProvider(account.id))) {
      return LoginNeeded(account);
    }

    final database = ref.watch(accountDatabaseProvider(account.id));
    if (database.isLoading) return const StartLoading();
    return switch (database.error) {
      null => LoggedIn(account),
      // It is from before the login.
      NotLoggedInException() => const StartLoading(),
      final error => _failed(error),
    };
  }

  /// Opens again what failed.
  void retry() {
    // All looked at first, because invalidating one can change the others.
    final accounts = ref.read(accountsNotifierProvider);
    final failed = <ProviderOrFamily>[
      if (ref.read(appDirectoriesProvider).hasError) appDirectoriesProvider,
      if (ref.read(accountStoreProvider).hasError) accountStoreProvider,
      if (accounts.hasError)
        accountsNotifierProvider
      else if (accounts.value?.selectedId case final id?)
        accountDatabaseProvider(id),
    ];
    failed.forEach(ref.invalidate);
  }

  static StorageFailed _failed(Object error) =>
      StorageFailed(updateNeeded: error is DatabaseTooNewException);
}
