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

  /// Read out by screen readers while something loads.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// Title of the login page.
  ///
  /// In en, this message translates to:
  /// **'Log in'**
  String get loginTitle;

  /// Shown on the login page, above the form, for an account that is logged out.
  ///
  /// In en, this message translates to:
  /// **'Log in again to continue.'**
  String get loginAgain;

  /// Label of the field for the name of a user.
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
  /// **'Deletes cached files. Settings stay on this device.'**
  String get logOutHint;

  /// Logs out of an account, and keeps the files that are cached on the device.
  ///
  /// In en, this message translates to:
  /// **'Log out and keep files'**
  String get logOutKeepFiles;

  /// Says what logging out and keeping files does. Shown below "Log out and keep files".
  ///
  /// In en, this message translates to:
  /// **'Cached files stay encrypted on this device. Asks you to unlock now, and when you log in again.'**
  String get logOutKeepFilesHint;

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

  /// Label of the field for the address of a server.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get serverAddressLabel;

  /// Label of the field for a password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// Button that makes the password in the field readable.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get showPassword;

  /// Button that hides the password in the field.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get hidePassword;

  /// Read out by screen readers while a login runs.
  ///
  /// In en, this message translates to:
  /// **'Logging in'**
  String get loggingIn;

  /// Button in the list of accounts that leads to a login to another account, and the title of that page.
  ///
  /// In en, this message translates to:
  /// **'Add account'**
  String get addAccount;

  /// Shown at the field for the server address when it is empty or not an address.
  ///
  /// In en, this message translates to:
  /// **'Enter the address of your server.'**
  String get enterServerAddress;

  /// Shown at the field for the username when it is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your username.'**
  String get enterUsername;

  /// Shown at the field for the password when it is empty.
  ///
  /// In en, this message translates to:
  /// **'Enter your password.'**
  String get enterPassword;

  /// Warning below the server address when it starts with http.
  ///
  /// In en, this message translates to:
  /// **'This address is not encrypted. Others in the network could read your password and documents. Use https if your server offers it.'**
  String get plainHttpWarning;

  /// Shown when a login failed because there is no connection.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check the address and your network.'**
  String get loginErrorNoConnection;

  /// Shown when a login failed because the server did not answer in time.
  ///
  /// In en, this message translates to:
  /// **'The server took too long to answer. Check the address and your network, or try again later.'**
  String get loginErrorTimeout;

  /// Shown when a login failed because the TLS certificate is expired, for another address, or from an unknown authority. There is no way to continue.
  ///
  /// In en, this message translates to:
  /// **'The certificate of the server is not trusted, so nothing was sent. Check the address, or ask the person who runs the server.'**
  String get loginErrorCertificate;

  /// Shown when a login failed because the address is not that of a Paperless-ngx server. Do not translate the name Paperless-ngx.
  ///
  /// In en, this message translates to:
  /// **'There is no Paperless-ngx server at this address. Check it, including the part after the server name.'**
  String get loginErrorNotPaperless;

  /// Shown when a login failed because the server does not offer the API version of the app. Do not translate the name Paperless-ngx.
  ///
  /// In en, this message translates to:
  /// **'This version of Paperless-ngx does not work with the app. The server, or the app, needs an update.'**
  String get loginErrorVersion;

  /// Shown when the server did not accept the login.
  ///
  /// In en, this message translates to:
  /// **'Username or password is wrong.'**
  String get loginErrorWrong;

  /// Shown when the server refuses further logins for some time.
  ///
  /// In en, this message translates to:
  /// **'{seconds, plural, =1{Too many attempts. Wait 1 second and try again.} other{Too many attempts. Wait {seconds} seconds and try again.}}'**
  String loginErrorLimit(int seconds);

  /// Shown when the server refuses further logins and does not say for how long.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Wait a few minutes and try again.'**
  String get loginErrorLimitUnknown;

  /// Shown when a login failed because of an error in the server.
  ///
  /// In en, this message translates to:
  /// **'The server has a problem. Try again later.'**
  String get loginErrorServer;

  /// Shown when a login failed because of an unexpected answer.
  ///
  /// In en, this message translates to:
  /// **'The server gave an answer that the app does not understand. Check the address, or ask the person who runs the server.'**
  String get loginErrorUnexpected;

  /// Shown when a login worked, but the account could not be stored on the device.
  ///
  /// In en, this message translates to:
  /// **'The account could not be stored on this device, and nothing was kept. Try again.'**
  String get loginErrorNotStored;

  /// Entry of the main menu, and the title of its page: all documents.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get menuDocuments;

  /// Entry of the main menu, and the title of its page: documents that are new.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get menuInbox;

  /// Entry of the main menu, and the title of its page: lists of documents that the user has saved.
  ///
  /// In en, this message translates to:
  /// **'Saved views'**
  String get menuSavedViews;

  /// Entry of the main menu, and the title of its page: the tags of documents.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get menuTags;

  /// Entry of the main menu, and the title of its page: the people and organizations that documents come from.
  ///
  /// In en, this message translates to:
  /// **'Correspondents'**
  String get menuCorrespondents;

  /// Entry of the main menu, and the title of its page: the types of documents, such as invoice.
  ///
  /// In en, this message translates to:
  /// **'Types'**
  String get menuTypes;

  /// Entry of the main menu, and the title of its page: where the server stores documents.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get menuStorage;

  /// Entry of the main menu, and the title of its page: settings of the app.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get menuSettings;

  /// Button that shows the main menu at the side of the window.
  ///
  /// In en, this message translates to:
  /// **'Show menu'**
  String get showMenu;

  /// Button that hides the main menu at the side of the window.
  ///
  /// In en, this message translates to:
  /// **'Hide menu'**
  String get hideMenu;

  /// Shown on a page that has not been built yet.
  ///
  /// In en, this message translates to:
  /// **'This page is not available yet.'**
  String get notAvailableYet;

  /// Shown instead of the list of documents when it is empty.
  ///
  /// In en, this message translates to:
  /// **'There are no documents.'**
  String get noDocuments;

  /// Shown instead of documents when there is no connection, or no answer in time.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check your network, or try again later.'**
  String get documentsErrorConnection;

  /// Shown instead of documents when loading them failed for another reason.
  ///
  /// In en, this message translates to:
  /// **'The documents could not be loaded.'**
  String get documentsErrorOther;

  /// Shown after the documents that have been loaded, above a button to try again.
  ///
  /// In en, this message translates to:
  /// **'More documents could not be loaded.'**
  String get moreDocumentsError;

  /// Button that lets the user choose how documents are shown.
  ///
  /// In en, this message translates to:
  /// **'View: {view}'**
  String documentsViewButton(String view);

  /// A way to show documents: text only, below each other.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get documentsViewList;

  /// A way to show documents: below each other, with a small picture.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get documentsViewCompact;

  /// A way to show documents: large pictures in a grid.
  ///
  /// In en, this message translates to:
  /// **'Thumbnails'**
  String get documentsViewThumbnails;

  /// Shown after the tags of a document: how many more it has, for which there is no room.
  ///
  /// In en, this message translates to:
  /// **'+{count}'**
  String moreTags(int count);

  /// Read out in place of moreTags.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 more tag} other{{count} more tags}}'**
  String moreTagsLabel(int count);

  /// Shown instead of a document that does not exist.
  ///
  /// In en, this message translates to:
  /// **'This document was not found.'**
  String get documentNotFound;

  /// Title of the page of a document whose own title is not known.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get documentTitle;

  /// Button that closes the document.
  ///
  /// In en, this message translates to:
  /// **'Close document'**
  String get closeDocument;

  /// Shown over a document: the page that is shown, and how many pages there are.
  ///
  /// In en, this message translates to:
  /// **'{page} / {count}'**
  String documentPage(int page, int count);

  /// Shown instead of a document that is not a PDF.
  ///
  /// In en, this message translates to:
  /// **'Documents of this type cannot be shown yet.'**
  String get documentTypeNotShown;

  /// Shown instead of a document that cannot be read, above a button to try again.
  ///
  /// In en, this message translates to:
  /// **'The document is damaged. You can try to download it again.'**
  String get documentDamaged;

  /// Shown instead of a document that needs a password.
  ///
  /// In en, this message translates to:
  /// **'Documents that are protected by a password cannot be shown yet.'**
  String get documentProtected;

  /// Shown instead of a document that the server does not let the user see.
  ///
  /// In en, this message translates to:
  /// **'You do not have permission to view this document.'**
  String get documentNoPermission;

  /// Shown instead of a document when loading it failed for another reason.
  ///
  /// In en, this message translates to:
  /// **'The document could not be loaded.'**
  String get documentErrorOther;

  /// Button that shows or hides the details of a document, and their title.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get documentInfo;

  /// Label of the title in the details of a document.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get documentTitleLabel;

  /// Label of the date in the details of a document.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get documentCreatedLabel;

  /// Label above the correspondent in the details of a document.
  ///
  /// In en, this message translates to:
  /// **'Correspondent'**
  String get documentCorrespondentLabel;

  /// Label above the type of a document, such as Invoice, in its details.
  ///
  /// In en, this message translates to:
  /// **'Document type'**
  String get documentTypeLabel;

  /// Label above the tags in the details of a document. Each tag is on a line of its own.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get documentTagsLabel;

  /// Title of the page that covers the locked app.
  ///
  /// In en, this message translates to:
  /// **'Paperless Satchel is locked'**
  String get lockTitle;

  /// Button that prompts for a face, a fingerprint or the screen lock of the device, and title of that prompt.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// Says what the prompt for a face, a fingerprint or the screen lock is for.
  ///
  /// In en, this message translates to:
  /// **'Unlock Paperless Satchel'**
  String get unlockReason;

  /// Shown on the locked page after a prompt that failed or was cancelled.
  ///
  /// In en, this message translates to:
  /// **'The app was not unlocked. Try again.'**
  String get unlockFailed;

  /// Shown on the locked page when the device has no screen lock any more.
  ///
  /// In en, this message translates to:
  /// **'This device has no screen lock, so the app cannot be unlocked. Set one up in the settings of the device, then try again. Your data is kept.'**
  String get lockUnavailable;

  /// Switch that turns on the lock of the app.
  ///
  /// In en, this message translates to:
  /// **'Lock the app'**
  String get lockSwitch;

  /// Below the switch that turns on the lock of the app.
  ///
  /// In en, this message translates to:
  /// **'Asks for your fingerprint, your face or the screen lock of this device'**
  String get lockSwitchText;

  /// Message after a prompt that failed or was cancelled when turning on the lock.
  ///
  /// In en, this message translates to:
  /// **'The lock was not turned on.'**
  String get lockNotTurnedOn;

  /// Message after a setting could not be stored.
  ///
  /// In en, this message translates to:
  /// **'The setting could not be saved.'**
  String get settingNotSaved;

  /// Shown on the settings page instead of the lock, on a device without a screen lock.
  ///
  /// In en, this message translates to:
  /// **'To lock the app, set up a screen lock in the settings of the device.'**
  String get lockNeedsScreenLock;

  /// Label of the slider for when the app asks to be unlocked.
  ///
  /// In en, this message translates to:
  /// **'When to require unlocking'**
  String get lockWhen;

  /// When to require unlocking: whenever the app comes back from the background, and when it starts.
  ///
  /// In en, this message translates to:
  /// **'On activate'**
  String get lockOnActivate;

  /// When to require unlocking: when the app starts.
  ///
  /// In en, this message translates to:
  /// **'On startup'**
  String get lockOnStartup;

  /// When to require unlocking: after the app was hidden for this time.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 minute} other{{count} minutes}}'**
  String lockAfterMinutes(int count);

  /// When to require unlocking: after the app was hidden for this time.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 hour} other{{count} hours}}'**
  String lockAfterHours(int count);

  /// When to require unlocking: after the app was hidden for this time.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String lockAfterDays(int count);

  /// When to require unlocking: after the app was hidden for this time.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 week} other{{count} weeks}}'**
  String lockAfterWeeks(int count);

  /// When to require unlocking: not at all.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get lockNever;

  /// Button that shows the documents of a correspondent.
  ///
  /// In en, this message translates to:
  /// **'Documents of {name}'**
  String correspondentDocuments(String name);

  /// How many documents a correspondent or a tag has.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document} other{{count} documents}}'**
  String documentCount(int count);

  /// Read out in place of the date of the last document of a correspondent, which is shown without words.
  ///
  /// In en, this message translates to:
  /// **'Last document: {date}'**
  String lastDocumentLabel(String date);

  /// Shown instead of the list of correspondents when there are none on the server.
  ///
  /// In en, this message translates to:
  /// **'There are no correspondents.'**
  String get noCorrespondents;

  /// Shown instead of the list of correspondents when the filter hides all of them.
  ///
  /// In en, this message translates to:
  /// **'No correspondents match the filter.'**
  String get noCorrespondentsMatch;

  /// Shown instead of correspondents when there is no connection, or no answer in time.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check your network, or try again later.'**
  String get correspondentsErrorConnection;

  /// Shown instead of correspondents when loading them failed for another reason.
  ///
  /// In en, this message translates to:
  /// **'The correspondents could not be loaded.'**
  String get correspondentsErrorOther;

  /// Read out by screen readers for the indicator that shows while the documents are retrieved again after pulling the list down.
  ///
  /// In en, this message translates to:
  /// **'Refreshing documents'**
  String get refreshingDocuments;

  /// An action that screen readers offer on the list of documents, which retrieves them again from the server.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshDocuments;

  /// Shown below the documents when they come from the device only, because the server cannot be reached.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. These documents were saved on this device. There may be more.'**
  String get documentsOffline;

  /// Shown below the documents when retrieving them again failed, and those shown are from before.
  ///
  /// In en, this message translates to:
  /// **'The documents could not be updated.'**
  String get documentsNotUpdated;

  /// Shown below the list of correspondents when it comes from the device only.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. These correspondents were saved on this device.'**
  String get correspondentsOffline;

  /// Shown below the list of correspondents when it comes from the device only, and some have never been retrieved.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. These correspondents were saved on this device. There may be more.'**
  String get correspondentsOfflineIncomplete;

  /// Shown below the list of correspondents when retrieving it failed, but all of it had been retrieved before.
  ///
  /// In en, this message translates to:
  /// **'The list could not be updated.'**
  String get correspondentsNotUpdated;

  /// Shown below the list of correspondents when retrieving the rest failed.
  ///
  /// In en, this message translates to:
  /// **'Not all correspondents could be loaded.'**
  String get correspondentsIncomplete;

  /// Read out by screen readers while more of a list loads.
  ///
  /// In en, this message translates to:
  /// **'Loading more'**
  String get loadingMore;

  /// Button that lets the user choose which entries of a list are shown, and the title of that dialog.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// Read out in place of filter when entries are hidden by one.
  ///
  /// In en, this message translates to:
  /// **'Filter, active'**
  String get filterActive;

  /// Button that removes all conditions of a filter.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get filterClear;

  /// Button that applies a filter.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get filterApply;

  /// Label of the field for a part of the name that entries must have.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get filterName;

  /// Label of the field for the smallest number of documents that entries must have.
  ///
  /// In en, this message translates to:
  /// **'Documents, at least'**
  String get filterMinDocuments;

  /// Label of the field for the largest number of documents that entries may have.
  ///
  /// In en, this message translates to:
  /// **'Documents, at most'**
  String get filterMaxDocuments;

  /// Label of the field for the earliest date of the last document.
  ///
  /// In en, this message translates to:
  /// **'Last document from'**
  String get filterLastFrom;

  /// Label of the field for the latest date of the last document.
  ///
  /// In en, this message translates to:
  /// **'Last document until'**
  String get filterLastTo;

  /// Button that lets the user choose a date.
  ///
  /// In en, this message translates to:
  /// **'Choose date: {label}'**
  String chooseDate(String label);

  /// Button that removes a date.
  ///
  /// In en, this message translates to:
  /// **'Clear date: {label}'**
  String clearDate(String label);

  /// Button that lets the user choose the order of a list.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sort;

  /// A way to sort: by name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get sortName;

  /// A way to sort: by the number of documents.
  ///
  /// In en, this message translates to:
  /// **'Number of documents'**
  String get sortDocumentCount;

  /// A way to sort: by the date of the last document.
  ///
  /// In en, this message translates to:
  /// **'Last document'**
  String get sortLastDocument;

  /// A direction to sort in.
  ///
  /// In en, this message translates to:
  /// **'Ascending'**
  String get sortAscending;

  /// A direction to sort in.
  ///
  /// In en, this message translates to:
  /// **'Descending'**
  String get sortDescending;

  /// Button that opens the search, and the hint in the empty search box.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// Button that closes the search and its results.
  ///
  /// In en, this message translates to:
  /// **'Close search'**
  String get closeSearch;

  /// Button that empties the search box.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// Title of a section of search results, with the number of all that match.
  ///
  /// In en, this message translates to:
  /// **'{section} ({count})'**
  String searchSection(String section, int count);

  /// Button below the first documents that were found. Shows all of them on a page of their own.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Show 1 document} other{Show all {count} documents}}'**
  String searchShowDocuments(int count);

  /// Button below the first tags or correspondents that were found. Shows the others too.
  ///
  /// In en, this message translates to:
  /// **'Show all {count}'**
  String searchShowAll(int count);

  /// Shown when a search finds no documents.
  ///
  /// In en, this message translates to:
  /// **'No documents match.'**
  String get noDocumentsMatch;

  /// Shown when a search finds no tags, also on the page of tags.
  ///
  /// In en, this message translates to:
  /// **'No tags match.'**
  String get noTagsMatch;

  /// Shown when a search finds no correspondents.
  ///
  /// In en, this message translates to:
  /// **'No correspondents match.'**
  String get noSearchCorrespondents;

  /// Shown below tags when some are missing.
  ///
  /// In en, this message translates to:
  /// **'Not all tags could be loaded.'**
  String get tagsIncomplete;

  /// Says that only documents with a tag are shown.
  ///
  /// In en, this message translates to:
  /// **'Tag: {name}'**
  String filteredByTag(String name);

  /// Says that only documents of a correspondent are shown.
  ///
  /// In en, this message translates to:
  /// **'Correspondent: {name}'**
  String filteredByCorrespondent(String name);

  /// Says that only documents that were found by a search are shown.
  ///
  /// In en, this message translates to:
  /// **'Search: {text}'**
  String filteredByText(String text);

  /// Says that only documents with a tag are shown whose name is not known.
  ///
  /// In en, this message translates to:
  /// **'One tag'**
  String get filteredByUnknownTag;

  /// Says that only documents of a correspondent are shown whose name is not known.
  ///
  /// In en, this message translates to:
  /// **'One correspondent'**
  String get filteredByUnknownCorrespondent;

  /// In the empty search box above the list of tags.
  ///
  /// In en, this message translates to:
  /// **'Search tags'**
  String get searchTags;

  /// Button that shows the documents of a tag.
  ///
  /// In en, this message translates to:
  /// **'Documents with the tag {name}'**
  String tagDocuments(String name);

  /// Read out for a tag in the tag cloud, where only its size shows how many documents it has.
  ///
  /// In en, this message translates to:
  /// **'{name}, {count, plural, =1{1 document} other{{count} documents}}'**
  String tagWithCount(String name, int count);

  /// Button above the list of tags. Shows them as a cloud, in which tags with more documents are larger.
  ///
  /// In en, this message translates to:
  /// **'Show as tag cloud'**
  String get showTagCloud;

  /// Button above the tag cloud. Shows the tags as a list.
  ///
  /// In en, this message translates to:
  /// **'Show as list'**
  String get showTagList;

  /// Shown instead of tags when there are none on the server.
  ///
  /// In en, this message translates to:
  /// **'There are no tags.'**
  String get noTags;

  /// Shown instead of tags when there is no connection, or no answer in time.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. Check your network, or try again later.'**
  String get tagsErrorConnection;

  /// Shown instead of tags when loading them failed for another reason.
  ///
  /// In en, this message translates to:
  /// **'The tags could not be loaded.'**
  String get tagsErrorOther;

  /// Shown below the tags when they come from the device only.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. These tags were saved on this device.'**
  String get tagsOffline;

  /// Shown below the tags when they come from the device only, and some have never been retrieved.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. These tags were saved on this device. There may be more.'**
  String get tagsOfflineIncomplete;

  /// Shown below the tags when retrieving them failed, but all had been retrieved before.
  ///
  /// In en, this message translates to:
  /// **'The tags could not be updated.'**
  String get tagsNotUpdated;

  /// Button that shows all documents again.
  ///
  /// In en, this message translates to:
  /// **'Remove filter'**
  String get removeFilter;

  /// Shown below Saved views in the main menu when the user has chosen none to show there.
  ///
  /// In en, this message translates to:
  /// **'No saved views are chosen for the menu. Choose them in the web app of your server, under Saved views.'**
  String get savedViewsNone;

  /// Shown below Saved views in the main menu when they could not be loaded and none are on the device.
  ///
  /// In en, this message translates to:
  /// **'The saved views could not be loaded.'**
  String get savedViewsError;

  /// Read out for a saved view in the main menu, with how many documents it has.
  ///
  /// In en, this message translates to:
  /// **'{name}, {count, plural, =1{1 document} other{{count} documents}}'**
  String savedViewWithCount(String name, int count);

  /// How many documents a saved view has, beside its name in the main menu.
  ///
  /// In en, this message translates to:
  /// **'{count}'**
  String savedViewCount(int count);

  /// Shown instead of the documents of a saved view whose filter comes from a newer server.
  ///
  /// In en, this message translates to:
  /// **'This view has a filter that this app does not know yet. Its documents are not shown, because they could be the wrong ones.'**
  String get savedViewUnknownRule;

  /// Shown instead of the documents of a saved view that the server no longer has.
  ///
  /// In en, this message translates to:
  /// **'This saved view does not exist, or you may no longer see it.'**
  String get savedViewGone;

  /// How many notes a document has, among the fields that a saved view shows of it.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 note} other{{count} notes}}'**
  String fieldNotes(int count);

  /// How many pages a document has, among the fields that a saved view shows of it.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 page} other{{count} pages}}'**
  String fieldPages(int count);

  /// The archive serial number of a document, among the fields that a saved view shows of it. ASN is the abbreviation that paperless-ngx uses.
  ///
  /// In en, this message translates to:
  /// **'ASN {number}'**
  String fieldAsn(int number);

  /// Among the fields that a saved view shows of a document: the user shares it with others.
  ///
  /// In en, this message translates to:
  /// **'Shared'**
  String get fieldShared;

  /// The value of a custom field that can be yes or no.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get fieldYes;

  /// The value of a custom field that can be yes or no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get fieldNo;

  /// The value of a custom field that links to other documents: how many it links to.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 document} other{{count} documents}}'**
  String fieldLinkedDocuments(int count);

  /// A custom field of a document and its value, among the fields that a saved view shows.
  ///
  /// In en, this message translates to:
  /// **'{name}: {value}'**
  String fieldNamed(String name, String value);

  /// Entry of the main menu, and the title of its page: the first page, with the saved views that the user chose for it.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get menuDashboard;

  /// Greeting at the top of the dashboard, with the user's first name or username.
  ///
  /// In en, this message translates to:
  /// **'Hello {name}'**
  String dashboardGreeting(String name);

  /// Greeting at the top of the dashboard when the user's name is not known.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get dashboardWelcome;

  /// Shown on the dashboard when the user has no saved views at all.
  ///
  /// In en, this message translates to:
  /// **'You have no saved views yet. Saved views are made in the web app of your server, in the list of documents.'**
  String get dashboardNoViews;

  /// Shown on the dashboard when the user has saved views, but none for the dashboard.
  ///
  /// In en, this message translates to:
  /// **'No saved views are chosen for the dashboard. Choose them in the web app of your server, under Saved views.'**
  String get dashboardNoneChosen;

  /// Shown on the dashboard when it comes from the device only, because the server cannot be reached.
  ///
  /// In en, this message translates to:
  /// **'The server cannot be reached. This is the dashboard saved on this device.'**
  String get dashboardOffline;

  /// Shown on the dashboard when asking the server again failed, and what is shown is from before.
  ///
  /// In en, this message translates to:
  /// **'The dashboard could not be updated.'**
  String get dashboardNotUpdated;

  /// Button of a saved view on the dashboard, which opens the view with all its documents.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get dashboardShowAll;

  /// Read out for the button that opens a saved view of the dashboard with all its documents.
  ///
  /// In en, this message translates to:
  /// **'Show all of {name}'**
  String dashboardShowAllOf(String name);

  /// Screen reader action that asks the server for the dashboard again.
  ///
  /// In en, this message translates to:
  /// **'Refresh the dashboard'**
  String get dashboardRefresh;

  /// Read out while the dashboard is asked for again.
  ///
  /// In en, this message translates to:
  /// **'Refreshing the dashboard'**
  String get dashboardRefreshing;

  /// Title of the list that opens when a document of the dashboard is touched and held: its correspondent and tags, each leading to their documents.
  ///
  /// In en, this message translates to:
  /// **'Documents related to {title}'**
  String relatedDocuments(String title);

  /// Screen reader action on a document of the dashboard that lists its correspondent and tags.
  ///
  /// In en, this message translates to:
  /// **'Show related documents'**
  String get relatedDocumentsAction;

  /// Entry of the list of related documents: the documents of a correspondent.
  ///
  /// In en, this message translates to:
  /// **'Documents of {name}'**
  String documentsOfCorrespondent(String name);

  /// Entry of the list of related documents: the documents with a tag.
  ///
  /// In en, this message translates to:
  /// **'Documents with the tag {name}'**
  String documentsWithTag(String name);

  /// Title of the section of the dashboard with the numbers of the server.
  ///
  /// In en, this message translates to:
  /// **'Statistics'**
  String get statisticsTitle;

  /// Statistic on the dashboard: how many documents have an inbox tag.
  ///
  /// In en, this message translates to:
  /// **'Documents in the inbox'**
  String get statisticsInbox;

  /// Statistic on the dashboard: how many documents the user can see.
  ///
  /// In en, this message translates to:
  /// **'Total documents'**
  String get statisticsTotal;

  /// Statistic on the dashboard: how many characters the text of all documents has.
  ///
  /// In en, this message translates to:
  /// **'Total characters'**
  String get statisticsCharacters;

  /// Statistic on the dashboard: the highest archive serial number. ASN is the abbreviation that paperless-ngx uses.
  ///
  /// In en, this message translates to:
  /// **'Current ASN'**
  String get statisticsAsn;

  /// Statistic on the dashboard: the share of each file type.
  ///
  /// In en, this message translates to:
  /// **'File types'**
  String get statisticsFileTypes;

  /// A file type and its share of all documents, on the dashboard.
  ///
  /// In en, this message translates to:
  /// **'{type}: {percent}'**
  String statisticsFileType(String type, String percent);

  /// Read out for a statistic on the dashboard and its number.
  ///
  /// In en, this message translates to:
  /// **'{name}: {value}'**
  String statisticsValue(String name, String value);

  /// Button over a document after following a reference or choosing a place, which returns to the page that was shown before.
  ///
  /// In en, this message translates to:
  /// **'Back to page {page}'**
  String documentBackToPage(int page);

  /// Read out for the page number of a document, which asks for a page to go to; and the title of that dialog.
  ///
  /// In en, this message translates to:
  /// **'Go to a page'**
  String get documentGoToPage;

  /// Label of the field for the page to go to in a document.
  ///
  /// In en, this message translates to:
  /// **'Page'**
  String get documentPageField;

  /// Help below the field for the page to go to: the pages that the document has.
  ///
  /// In en, this message translates to:
  /// **'From 1 to {count}'**
  String documentPageRange(int count);

  /// Button that goes to the page that was entered.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get documentGo;

  /// Button and title of the panel with the outline (bookmarks) of a PDF: its chapters and sections.
  ///
  /// In en, this message translates to:
  /// **'Outline'**
  String get documentOutline;

  /// Button that opens the search in the text of a document; and the hint of its field.
  ///
  /// In en, this message translates to:
  /// **'Search in the document'**
  String get documentSearch;

  /// Button that closes the search in a document.
  ///
  /// In en, this message translates to:
  /// **'Close the search'**
  String get documentSearchClose;

  /// Button that shows the next place where the search was found.
  ///
  /// In en, this message translates to:
  /// **'Next match'**
  String get documentSearchNext;

  /// Button that shows the previous place where the search was found.
  ///
  /// In en, this message translates to:
  /// **'Previous match'**
  String get documentSearchPrevious;

  /// Which match of a search in a document is shown, and how many there are.
  ///
  /// In en, this message translates to:
  /// **'{current} of {count}'**
  String documentSearchCount(int current, int count);

  /// Which match of a search in a document is shown, when there are more than the app keeps.
  ///
  /// In en, this message translates to:
  /// **'{current} of more than {count}'**
  String documentSearchCountMore(int current, int count);

  /// Shown in the search of a document when there is no match.
  ///
  /// In en, this message translates to:
  /// **'Not found'**
  String get documentSearchNone;

  /// Shown in the search of a document that has no text, such as a scan without recognized text.
  ///
  /// In en, this message translates to:
  /// **'This document has no text to search.'**
  String get documentSearchNoText;

  /// Read out for the progress of a search in a long document.
  ///
  /// In en, this message translates to:
  /// **'Searching'**
  String get documentSearching;

  /// Title of the dialog that asks before a web address in a document is opened.
  ///
  /// In en, this message translates to:
  /// **'Open this link?'**
  String get linkTitle;

  /// Label of the site that a link leads to, in the dialog before it is opened.
  ///
  /// In en, this message translates to:
  /// **'Site'**
  String get linkSite;

  /// Label of what follows the site in a link: its path and query.
  ///
  /// In en, this message translates to:
  /// **'Address on the site'**
  String get linkPath;

  /// Warning in the dialog before a link is opened, when its address has a name or password before the site.
  ///
  /// In en, this message translates to:
  /// **'Before the site: {name}. This is not the site, and can make the address look like another.'**
  String linkUserInfo(String name);

  /// Warning in the dialog before a link is opened, when it uses http instead of https.
  ///
  /// In en, this message translates to:
  /// **'This address is not encrypted. Others in the network can read what is sent.'**
  String get linkNotEncrypted;

  /// Title of the dialog that asks before a mail link in a document is opened.
  ///
  /// In en, this message translates to:
  /// **'Write an email?'**
  String get linkMailTitle;

  /// Label of the addresses of a mail link, in the dialog before it is opened.
  ///
  /// In en, this message translates to:
  /// **'To'**
  String get linkMailTo;

  /// Label of the subject that a mail link fills in.
  ///
  /// In en, this message translates to:
  /// **'Subject'**
  String get linkMailSubject;

  /// Label of the text that a mail link fills in.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get linkMailBody;

  /// Title of the dialog that asks before a phone link in a document is opened.
  ///
  /// In en, this message translates to:
  /// **'Call this number?'**
  String get linkPhoneTitle;

  /// Button that opens a link in the browser or another app.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get linkOpen;

  /// Button that copies the address of a link.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get linkCopy;

  /// Shown after the address of a link was copied.
  ///
  /// In en, this message translates to:
  /// **'The address was copied.'**
  String get linkCopied;

  /// Shown when a link in a document leads somewhere other than a web, mail or phone address.
  ///
  /// In en, this message translates to:
  /// **'This kind of link cannot be opened.'**
  String get linkRefused;

  /// Shown when a link cannot be opened because no app is there for it.
  ///
  /// In en, this message translates to:
  /// **'No app on this device can open this link.'**
  String get linkNoApp;

  /// Read out for the page number of a document, a button that asks for a page to go to.
  ///
  /// In en, this message translates to:
  /// **'Page {page} of {count}, go to a page'**
  String documentPageButton(int page, int count);

  /// The page of an entry of the outline of a PDF.
  ///
  /// In en, this message translates to:
  /// **'{page}'**
  String documentOutlinePage(int page);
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
