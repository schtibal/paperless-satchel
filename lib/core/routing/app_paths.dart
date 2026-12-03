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

  /// The part below an account that shows its documents with a filter.
  static const matching = 'matching';

  /// The part below an account that lists its correspondents.
  static const correspondents = 'correspondents';

  /// The name of the part that holds a correspondent's ID.
  static const correspondentId = 'correspondent';

  /// The part below an account that shows its tags.
  static const tags = 'tags';

  /// The name of the part that holds a tag's ID.
  static const tagId = 'tag';

  /// The part below an account that shows the dashboard, the first page.
  static const dashboard = 'dashboard';

  /// The part below an account that saved views are below.
  static const views = 'views';

  /// The name of the part that holds a saved view's ID.
  static const viewId = 'view';

  static String home(String accountId) => '/accounts/$accountId';

  static String document(String accountId, int documentId) =>
      '${home(accountId)}/$documents/$documentId';

  /// The documents of a correspondent.
  static String correspondent(String accountId, int correspondentId) =>
      '${home(accountId)}/$correspondents/$correspondentId';

  /// The documents of a tag.
  static String tag(String accountId, int tagId) =>
      '${home(accountId)}/$tags/$tagId';

  /// The dashboard of an account.
  static String dashboardOf(String accountId) =>
      '${home(accountId)}/$dashboard';

  /// The documents of a saved view.
  static String view(String accountId, int viewId) =>
      '${home(accountId)}/$views/$viewId';

  /// The page of the main menu with [path]. The first page if that is empty.
  static String menuEntry(String accountId, String path) =>
      path.isEmpty ? home(accountId) : '${home(accountId)}/$path';
}
