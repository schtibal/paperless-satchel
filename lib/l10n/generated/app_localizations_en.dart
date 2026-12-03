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
  String get logOutHint =>
      'Deletes cached files. Settings stay on this device.';

  @override
  String get logOutKeepFiles => 'Log out and keep files';

  @override
  String get logOutKeepFilesHint =>
      'Cached files stay encrypted on this device. Asks you to unlock now, and when you log in again.';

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

  @override
  String get serverAddressLabel => 'Server address';

  @override
  String get passwordLabel => 'Password';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get loggingIn => 'Logging in';

  @override
  String get addAccount => 'Add account';

  @override
  String get enterServerAddress => 'Enter the address of your server.';

  @override
  String get enterUsername => 'Enter your username.';

  @override
  String get enterPassword => 'Enter your password.';

  @override
  String get plainHttpWarning =>
      'This address is not encrypted. Others in the network could read your password and documents. Use https if your server offers it.';

  @override
  String get loginErrorNoConnection =>
      'The server cannot be reached. Check the address and your network.';

  @override
  String get loginErrorTimeout =>
      'The server took too long to answer. Check the address and your network, or try again later.';

  @override
  String get loginErrorCertificate =>
      'The certificate of the server is not trusted, so nothing was sent. Check the address, or ask the person who runs the server.';

  @override
  String get loginErrorNotPaperless =>
      'There is no Paperless-ngx server at this address. Check it, including the part after the server name.';

  @override
  String get loginErrorVersion =>
      'This version of Paperless-ngx does not work with the app. The server, or the app, needs an update.';

  @override
  String get loginErrorWrong => 'Username or password is wrong.';

  @override
  String loginErrorLimit(int seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: 'Too many attempts. Wait $secondsString seconds and try again.',
      one: 'Too many attempts. Wait 1 second and try again.',
    );
    return '$_temp0';
  }

  @override
  String get loginErrorLimitUnknown =>
      'Too many attempts. Wait a few minutes and try again.';

  @override
  String get loginErrorServer => 'The server has a problem. Try again later.';

  @override
  String get loginErrorUnexpected =>
      'The server gave an answer that the app does not understand. Check the address, or ask the person who runs the server.';

  @override
  String get loginErrorNotStored =>
      'The account could not be stored on this device, and nothing was kept. Try again.';

  @override
  String get menuDocuments => 'Documents';

  @override
  String get menuInbox => 'Inbox';

  @override
  String get menuSavedViews => 'Saved views';

  @override
  String get menuTags => 'Tags';

  @override
  String get menuCorrespondents => 'Correspondents';

  @override
  String get menuTypes => 'Types';

  @override
  String get menuStorage => 'Storage';

  @override
  String get menuSettings => 'Settings';

  @override
  String get showMenu => 'Show menu';

  @override
  String get hideMenu => 'Hide menu';

  @override
  String get notAvailableYet => 'This page is not available yet.';

  @override
  String get noDocuments => 'There are no documents.';

  @override
  String get documentsErrorConnection =>
      'The server cannot be reached. Check your network, or try again later.';

  @override
  String get documentsErrorOther => 'The documents could not be loaded.';

  @override
  String get moreDocumentsError => 'More documents could not be loaded.';

  @override
  String documentsViewButton(String view) {
    return 'View: $view';
  }

  @override
  String get documentsViewList => 'List';

  @override
  String get documentsViewCompact => 'Compact';

  @override
  String get documentsViewThumbnails => 'Thumbnails';

  @override
  String moreTags(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '+$countString';
  }

  @override
  String moreTagsLabel(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more tags',
      one: '1 more tag',
    );
    return '$_temp0';
  }

  @override
  String get documentNotFound => 'This document was not found.';

  @override
  String get documentTitle => 'Document';

  @override
  String get closeDocument => 'Close document';

  @override
  String documentPage(int page, int count) {
    final intl.NumberFormat pageNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String pageString = pageNumberFormat.format(page);
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$pageString / $countString';
  }

  @override
  String get documentTypeNotShown =>
      'Documents of this type cannot be shown yet.';

  @override
  String get documentDamaged =>
      'The document is damaged. You can try to download it again.';

  @override
  String get documentProtected =>
      'Documents that are protected by a password cannot be shown yet.';

  @override
  String get documentNoPermission =>
      'You do not have permission to view this document.';

  @override
  String get documentErrorOther => 'The document could not be loaded.';

  @override
  String get documentInfo => 'Info';

  @override
  String get documentTitleLabel => 'Title';

  @override
  String get documentCreatedLabel => 'Created';

  @override
  String get documentCorrespondentLabel => 'Correspondent';

  @override
  String get documentTypeLabel => 'Document type';

  @override
  String get documentTagsLabel => 'Tags';

  @override
  String get lockTitle => 'Paperless Satchel is locked';

  @override
  String get unlock => 'Unlock';

  @override
  String get unlockReason => 'Unlock Paperless Satchel';

  @override
  String get unlockFailed => 'The app was not unlocked. Try again.';

  @override
  String get lockUnavailable =>
      'This device has no screen lock, so the app cannot be unlocked. Set one up in the settings of the device, then try again. Your data is kept.';

  @override
  String get lockSwitch => 'Lock the app';

  @override
  String get lockSwitchText =>
      'Asks for your fingerprint, your face or the screen lock of this device';

  @override
  String get lockNotTurnedOn => 'The lock was not turned on.';

  @override
  String get settingNotSaved => 'The setting could not be saved.';

  @override
  String get lockNeedsScreenLock =>
      'To lock the app, set up a screen lock in the settings of the device.';

  @override
  String get lockWhen => 'When to require unlocking';

  @override
  String get lockOnActivate => 'On activate';

  @override
  String get lockOnStartup => 'On startup';

  @override
  String lockAfterMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String lockAfterHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String lockAfterDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String lockAfterWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weeks',
      one: '1 week',
    );
    return '$_temp0';
  }

  @override
  String get lockNever => 'Never';

  @override
  String correspondentDocuments(String name) {
    return 'Documents of $name';
  }

  @override
  String documentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String lastDocumentLabel(String date) {
    return 'Last document: $date';
  }

  @override
  String get noCorrespondents => 'There are no correspondents.';

  @override
  String get noCorrespondentsMatch => 'No correspondents match the filter.';

  @override
  String get correspondentsErrorConnection =>
      'The server cannot be reached. Check your network, or try again later.';

  @override
  String get correspondentsErrorOther =>
      'The correspondents could not be loaded.';

  @override
  String get refreshingDocuments => 'Refreshing documents';

  @override
  String get refreshDocuments => 'Refresh';

  @override
  String get documentsOffline =>
      'The server cannot be reached. These documents were saved on this device. There may be more.';

  @override
  String get documentsNotUpdated => 'The documents could not be updated.';

  @override
  String get correspondentsOffline =>
      'The server cannot be reached. These correspondents were saved on this device.';

  @override
  String get correspondentsOfflineIncomplete =>
      'The server cannot be reached. These correspondents were saved on this device. There may be more.';

  @override
  String get correspondentsNotUpdated => 'The list could not be updated.';

  @override
  String get correspondentsIncomplete =>
      'Not all correspondents could be loaded.';

  @override
  String get loadingMore => 'Loading more';

  @override
  String get filter => 'Filter';

  @override
  String get filterActive => 'Filter, active';

  @override
  String get filterClear => 'Clear';

  @override
  String get filterApply => 'Apply';

  @override
  String get filterName => 'Name';

  @override
  String get filterMinDocuments => 'Documents, at least';

  @override
  String get filterMaxDocuments => 'Documents, at most';

  @override
  String get filterLastFrom => 'Last document from';

  @override
  String get filterLastTo => 'Last document until';

  @override
  String chooseDate(String label) {
    return 'Choose date: $label';
  }

  @override
  String clearDate(String label) {
    return 'Clear date: $label';
  }

  @override
  String get sort => 'Sort';

  @override
  String get sortName => 'Name';

  @override
  String get sortDocumentCount => 'Number of documents';

  @override
  String get sortLastDocument => 'Last document';

  @override
  String get sortAscending => 'Ascending';

  @override
  String get sortDescending => 'Descending';

  @override
  String get search => 'Search';

  @override
  String get closeSearch => 'Close search';

  @override
  String get clearSearch => 'Clear search';

  @override
  String searchSection(String section, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$section ($countString)';
  }

  @override
  String searchShowDocuments(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show all $countString documents',
      one: 'Show 1 document',
    );
    return '$_temp0';
  }

  @override
  String searchShowAll(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Show all $countString';
  }

  @override
  String get noDocumentsMatch => 'No documents match.';

  @override
  String get noTagsMatch => 'No tags match.';

  @override
  String get noSearchCorrespondents => 'No correspondents match.';

  @override
  String get tagsIncomplete => 'Not all tags could be loaded.';

  @override
  String filteredByTag(String name) {
    return 'Tag: $name';
  }

  @override
  String filteredByCorrespondent(String name) {
    return 'Correspondent: $name';
  }

  @override
  String filteredByText(String text) {
    return 'Search: $text';
  }

  @override
  String get filteredByUnknownTag => 'One tag';

  @override
  String get filteredByUnknownCorrespondent => 'One correspondent';

  @override
  String get searchTags => 'Search tags';

  @override
  String tagDocuments(String name) {
    return 'Documents with the tag $name';
  }

  @override
  String tagWithCount(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString documents',
      one: '1 document',
    );
    return '$name, $_temp0';
  }

  @override
  String get showTagCloud => 'Show as tag cloud';

  @override
  String get showTagList => 'Show as list';

  @override
  String get noTags => 'There are no tags.';

  @override
  String get tagsErrorConnection =>
      'The server cannot be reached. Check your network, or try again later.';

  @override
  String get tagsErrorOther => 'The tags could not be loaded.';

  @override
  String get tagsOffline =>
      'The server cannot be reached. These tags were saved on this device.';

  @override
  String get tagsOfflineIncomplete =>
      'The server cannot be reached. These tags were saved on this device. There may be more.';

  @override
  String get tagsNotUpdated => 'The tags could not be updated.';

  @override
  String get removeFilter => 'Remove filter';

  @override
  String get savedViewsNone =>
      'No saved views are chosen for the menu. Choose them in the web app of your server, under Saved views.';

  @override
  String get savedViewsError => 'The saved views could not be loaded.';

  @override
  String savedViewWithCount(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString documents',
      one: '1 document',
    );
    return '$name, $_temp0';
  }

  @override
  String savedViewCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString';
  }

  @override
  String get savedViewUnknownRule =>
      'This view has a filter that this app does not know yet. Its documents are not shown, because they could be the wrong ones.';

  @override
  String get savedViewGone =>
      'This saved view does not exist, or you may no longer see it.';

  @override
  String fieldNotes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString notes',
      one: '1 note',
    );
    return '$_temp0';
  }

  @override
  String fieldPages(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pages',
      one: '1 page',
    );
    return '$_temp0';
  }

  @override
  String fieldAsn(int number) {
    return 'ASN $number';
  }

  @override
  String get fieldShared => 'Shared';

  @override
  String get fieldYes => 'Yes';

  @override
  String get fieldNo => 'No';

  @override
  String fieldLinkedDocuments(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String fieldNamed(String name, String value) {
    return '$name: $value';
  }

  @override
  String get menuDashboard => 'Dashboard';

  @override
  String dashboardGreeting(String name) {
    return 'Hello $name';
  }

  @override
  String get dashboardWelcome => 'Welcome';

  @override
  String get dashboardNoViews =>
      'You have no saved views yet. Saved views are made in the web app of your server, in the list of documents.';

  @override
  String get dashboardNoneChosen =>
      'No saved views are chosen for the dashboard. Choose them in the web app of your server, under Saved views.';

  @override
  String get dashboardOffline =>
      'The server cannot be reached. This is the dashboard saved on this device.';

  @override
  String get dashboardNotUpdated => 'The dashboard could not be updated.';

  @override
  String get dashboardShowAll => 'Show all';

  @override
  String dashboardShowAllOf(String name) {
    return 'Show all of $name';
  }

  @override
  String get dashboardRefresh => 'Refresh the dashboard';

  @override
  String get dashboardRefreshing => 'Refreshing the dashboard';

  @override
  String relatedDocuments(String title) {
    return 'Documents related to $title';
  }

  @override
  String get relatedDocumentsAction => 'Show related documents';

  @override
  String documentsOfCorrespondent(String name) {
    return 'Documents of $name';
  }

  @override
  String documentsWithTag(String name) {
    return 'Documents with the tag $name';
  }

  @override
  String get statisticsTitle => 'Statistics';

  @override
  String get statisticsInbox => 'Documents in the inbox';

  @override
  String get statisticsTotal => 'Total documents';

  @override
  String get statisticsCharacters => 'Total characters';

  @override
  String get statisticsAsn => 'Current ASN';

  @override
  String get statisticsFileTypes => 'File types';

  @override
  String statisticsFileType(String type, String percent) {
    return '$type: $percent';
  }

  @override
  String statisticsValue(String name, String value) {
    return '$name: $value';
  }

  @override
  String documentBackToPage(int page) {
    return 'Back to page $page';
  }

  @override
  String get documentGoToPage => 'Go to a page';

  @override
  String get documentPageField => 'Page';

  @override
  String documentPageRange(int count) {
    return 'From 1 to $count';
  }

  @override
  String get documentGo => 'Go';

  @override
  String get documentOutline => 'Outline';

  @override
  String get documentSearch => 'Search in the document';

  @override
  String get documentSearchClose => 'Close the search';

  @override
  String get documentSearchNext => 'Next match';

  @override
  String get documentSearchPrevious => 'Previous match';

  @override
  String documentSearchCount(int current, int count) {
    return '$current of $count';
  }

  @override
  String documentSearchCountMore(int current, int count) {
    return '$current of more than $count';
  }

  @override
  String get documentSearchNone => 'Not found';

  @override
  String get documentSearchNoText => 'This document has no text to search.';

  @override
  String get documentSearching => 'Searching';

  @override
  String get linkTitle => 'Open this link?';

  @override
  String get linkSite => 'Site';

  @override
  String get linkPath => 'Address on the site';

  @override
  String linkUserInfo(String name) {
    return 'Before the site: $name. This is not the site, and can make the address look like another.';
  }

  @override
  String get linkNotEncrypted =>
      'This address is not encrypted. Others in the network can read what is sent.';

  @override
  String get linkMailTitle => 'Write an email?';

  @override
  String get linkMailTo => 'To';

  @override
  String get linkMailSubject => 'Subject';

  @override
  String get linkMailBody => 'Text';

  @override
  String get linkPhoneTitle => 'Call this number?';

  @override
  String get linkOpen => 'Open';

  @override
  String get linkCopy => 'Copy';

  @override
  String get linkCopied => 'The address was copied.';

  @override
  String get linkRefused => 'This kind of link cannot be opened.';

  @override
  String get linkNoApp => 'No app on this device can open this link.';

  @override
  String documentPageButton(int page, int count) {
    final intl.NumberFormat pageNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String pageString = pageNumberFormat.format(page);
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Page $pageString of $countString, go to a page';
  }

  @override
  String documentOutlinePage(int page) {
    final intl.NumberFormat pageNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String pageString = pageNumberFormat.format(page);

    return '$pageString';
  }
}
