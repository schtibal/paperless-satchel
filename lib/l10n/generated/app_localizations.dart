import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// Name of the app. It is a product name, so do not translate it.
  ///
  /// In en, this message translates to:
  /// **'Paperless Satchel'**
  String get appTitle;

  /// Shown with the app name to say which server the app works with. Do not translate the name Paperless-ngx.
  ///
  /// In en, this message translates to:
  /// **'For Paperless-ngx servers'**
  String get appSubtitle;

  /// Read out by screen readers while the app starts.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// Title of the login page.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginTitle;

  /// Shown on the login page, above the server address and username of an account that is logged out.
  ///
  /// In en, this message translates to:
  /// **'Log in again to continue.'**
  String get loginAgain;

  /// Shown on the login page while the app is under development.
  ///
  /// In en, this message translates to:
  /// **'You cannot log in yet in this version of the app.'**
  String get loginPlaceholder;

  /// Label for the address of a server.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get serverLabel;

  /// Label for the name of a user.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usernameLabel;

  /// Title of the page that is shown when the data on the device cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Data cannot be opened'**
  String get storageErrorTitle;

  /// Text of the page that is shown when the data on the device cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'The app could not open its data on this device. Nothing has been deleted.'**
  String get storageErrorText;

  /// Title of the page that is shown when a newer version of the app has changed the data on the device.
  ///
  /// In en, this message translates to:
  /// **'Update needed'**
  String get updateNeededTitle;

  /// Text of the page that is shown when a newer version of the app has changed the data on the device.
  ///
  /// In en, this message translates to:
  /// **'The data on this device was changed by a newer version of the app. Update the app to open it. Nothing has been deleted.'**
  String get updateNeededText;

  /// Button that tries again what failed.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get retry;

  /// Button that closes a question and changes nothing.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// Button that opens the list of accounts, and the title of that list.
  ///
  /// In en, this message translates to:
  /// **'Accounts'**
  String get accounts;

  /// Shown below an account in the list that is logged out.
  ///
  /// In en, this message translates to:
  /// **'Logged out'**
  String get accountLoggedOut;

  /// Button next to an account in the list. Opens a menu to log out of or remove it.
  ///
  /// In en, this message translates to:
  /// **'Actions for {username}'**
  String accountActions(String username);

  /// Logs out of an account.
  ///
  /// In en, this message translates to:
  /// **'Log out'**
  String get logOut;

  /// Says what logging out does. Shown below "Log out".
  ///
  /// In en, this message translates to:
  /// **'Data on this device stays.'**
  String get logOutHint;

  /// Removes an account from the app.
  ///
  /// In en, this message translates to:
  /// **'Remove account'**
  String get removeAccount;

  /// Says what removing an account does. Shown below "Remove account".
  ///
  /// In en, this message translates to:
  /// **'Deletes its data on this device. The server keeps its documents.'**
  String get removeAccountHint;

  /// Title of the question that is asked before an account is removed.
  ///
  /// In en, this message translates to:
  /// **'Remove this account?'**
  String get removeAccountQuestion;

  /// Text of the question that is asked before an account is removed.
  ///
  /// In en, this message translates to:
  /// **'The data of {username} on this device will be deleted. Documents on the server stay.'**
  String removeAccountText(String username);

  /// Shown in the list of accounts when switching to, logging out of or removing an account failed.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Try again.'**
  String get accountChangeFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
