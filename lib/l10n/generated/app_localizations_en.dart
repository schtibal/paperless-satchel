// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Paperless Satchel';

  @override
  String get appSubtitle => 'For Paperless-ngx servers';

  @override
  String get loading => 'Loading';

  @override
  String get loginTitle => 'Log in';

  @override
  String get loginAgain => 'Log in again to continue.';

  @override
  String get loginPlaceholder =>
      'You cannot log in yet in this version of the app.';

  @override
  String get serverLabel => 'Server';

  @override
  String get usernameLabel => 'Username';

  @override
  String get storageErrorTitle => 'Data cannot be opened';

  @override
  String get storageErrorText =>
      'The app could not open its data on this device. Nothing has been deleted.';

  @override
  String get updateNeededTitle => 'Update needed';

  @override
  String get updateNeededText =>
      'The data on this device was changed by a newer version of the app. Update the app to open it. Nothing has been deleted.';

  @override
  String get retry => 'Try again';

  @override
  String get cancel => 'Cancel';

  @override
  String get accounts => 'Accounts';

  @override
  String get accountLoggedOut => 'Logged out';

  @override
  String accountActions(String username) {
    return 'Actions for $username';
  }

  @override
  String get logOut => 'Log out';

  @override
  String get logOutHint => 'Data on this device stays.';

  @override
  String get removeAccount => 'Remove account';

  @override
  String get removeAccountHint =>
      'Deletes its data on this device. The server keeps its documents.';

  @override
  String get removeAccountQuestion => 'Remove this account?';

  @override
  String removeAccountText(String username) {
    return 'The data of $username on this device will be deleted. Documents on the server stay.';
  }

  @override
  String get accountChangeFailed => 'That did not work. Try again.';
}
