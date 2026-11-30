/// The addresses of pages, for features to lead to each other.
abstract final class AppPaths {
  static const loading = '/loading';
  static const login = '/login';
  static const storageError = '/storage-error';

  /// The name of the part that holds an account's ID.
  static const account = 'account';

  /// Pages of an account are below this.
  static const accountPattern = '/accounts/:$account';

  /// The part after the first page of a state, where the user can add an account.
  static const addAccount = 'add';

  static String home(String accountId) => '/accounts/$accountId';
}
