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

  /// The part below an account that shows the settings.
  static const settings = 'settings';

  /// The part below an account that its documents are below.
  static const documents = 'documents';

  /// The name of the part that holds a document's ID.
  static const documentId = 'document';

  /// A document, below an account.
  static const documentPattern = '$documents/:$documentId';

  /// The part below an account that lists its correspondents.
  static const correspondents = 'correspondents';

  /// The name of the part that holds a correspondent's ID.
  static const correspondentId = 'correspondent';

  static String home(String accountId) => '/accounts/$accountId';

  static String document(String accountId, int documentId) =>
      '${home(accountId)}/$documents/$documentId';

  /// The documents of a correspondent.
  static String correspondent(String accountId, int correspondentId) =>
      '${home(accountId)}/$correspondents/$correspondentId';

  /// A document that was opened from those of a correspondent.
  static String correspondentDocument(
    String accountId,
    int correspondentId,
    int documentId,
  ) => '${correspondent(accountId, correspondentId)}/$documents/$documentId';

  /// The page of the main menu with [path]. The first page if that is empty.
  static String menuEntry(String accountId, String path) =>
      path.isEmpty ? home(accountId) : '${home(accountId)}/$path';
}
