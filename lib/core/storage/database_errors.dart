/// Why a database could not be used. Nothing has been deleted.
///
/// These hold no path, key or statement, so they are safe to log.
sealed class DatabaseOpenException implements Exception {
  const DatabaseOpenException();
}

/// The library ignores keys, and would write readable files.
class EncryptionUnavailableException extends DatabaseOpenException {
  const EncryptionUnavailableException();

  @override
  String toString() => 'The SQLite library does not encrypt';
}

/// The file is there, but its key is not.
class DatabaseKeyMissingException extends DatabaseOpenException {
  const DatabaseKeyMissingException();

  @override
  String toString() => 'The database has no key';
}

/// The key is wrong, or the file is damaged. SQLite cannot tell which.
class DatabaseUnreadableException extends DatabaseOpenException {
  const DatabaseUnreadableException();

  @override
  String toString() => 'The database cannot be read with its key';
}

/// A later version of the app has changed the database.
class DatabaseTooNewException extends DatabaseOpenException {
  const DatabaseTooNewException();

  @override
  String toString() => 'The database needs a newer version of the app';
}

/// The file belongs to another account.
class WrongDatabaseOwnerException extends DatabaseOpenException {
  const WrongDatabaseOwnerException();

  @override
  String toString() => 'The database belongs to another account';
}

/// The account has no token, so its database stays closed.
class NotLoggedInException extends DatabaseOpenException {
  const NotLoggedInException();

  @override
  String toString() => 'The account is not logged in';
}
