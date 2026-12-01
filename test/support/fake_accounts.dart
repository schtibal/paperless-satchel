import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';

/// Accounts for tests.
Account fakeAccount(String id) => Account(
  id: id,
  serverUrl: Uri.parse('https://docs.example.com/$id'),
  username: 'user-$id',
);

AccountStatus fakeStatus(String id, {bool loggedIn = true}) =>
    AccountStatus(account: fakeAccount(id), loggedIn: loggedIn);

/// Has the accounts that a test gives it, and remembers what is asked of it.
class FakeAccounts extends AccountsNotifier {
  FakeAccounts(List<AccountStatus> accounts, {String? selectedId})
    : _initial = AccountsState(accounts: accounts, selectedId: selectedId);

  final AccountsState _initial;
  final calls = <String>[];

  /// Happens during each call.
  void Function()? during;

  /// What each call throws, if anything.
  Exception? error;

  @override
  Future<AccountsState> build() async => _initial;

  @override
  Future<void> select(String id) => _call('select $id');

  @override
  Future<void> logOut(String id, {bool keepFiles = false}) =>
      _call(keepFiles ? 'logOut $id, keep files' : 'logOut $id');

  @override
  Future<void> remove(String id) => _call('remove $id');

  Future<void> _call(String call) async {
    calls.add(call);
    during?.call();
    if (error case final error?) throw error;
  }
}
