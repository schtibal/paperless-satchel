import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/network/server_api.dart';

/// The login worked, but the account could not be stored.
class AccountNotStoredException implements Exception {
  const AccountNotStoredException();
}

final loginServiceProvider = Provider<LoginService>(LoginService.new);

class LoginService {
  const LoginService(this._ref);

  final Ref _ref;

  /// Checks the server, logs in, and stores the account, which becomes the
  /// active one. From [onStoring] on, [cancel] has no effect.
  Future<Account> logIn({
    required Uri serverUrl,
    required String username,
    required String password,
    Future<void>? cancel,
    void Function()? onStoring,
  }) async {
    final api = ServerApi(
      serverUrl: serverUrl,
      httpClient: _ref.read(httpClientProvider),
    );
    await api.check(cancel: cancel);
    final token = await api.logIn(
      username: username,
      password: password,
      cancel: cancel,
    );

    onStoring?.call();
    try {
      return await _ref
          .read(accountsNotifierProvider.notifier)
          .add(serverUrl: serverUrl, username: username, token: token);
    } on Exception {
      throw const AccountNotStoredException();
    }
  }
}
