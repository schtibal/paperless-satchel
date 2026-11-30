import 'dart:async';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/login/data/login_service.dart';

import '../../support/fake_accounts.dart';

/// Remembers logins, which go on until a test ends them.
class FakeLogin implements LoginService {
  final calls = <(Uri, String, String)>[];
  late Completer<Account> _result;
  void Function()? _onStoring;

  @override
  Future<Account> logIn({
    required Uri serverUrl,
    required String username,
    required String password,
    Future<void>? cancel,
    void Function()? onStoring,
  }) {
    calls.add((serverUrl, username, password));
    final result = _result = Completer();
    _onStoring = onStoring;
    unawaited(
      cancel?.then((_) {
        if (!ignoreCancel && !result.isCompleted) {
          result.completeError(const RequestCancelledException());
        }
      }),
    );
    return result.future;
  }

  bool get ended => _result.isCompleted;

  /// As once the account is being stored.
  bool ignoreCancel = false;

  void store() {
    ignoreCancel = true;
    _onStoring!();
  }

  void succeed() => _result.complete(fakeAccount('a'));

  void fail(Exception error) => _result.completeError(error);
}
