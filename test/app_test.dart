import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';
import 'package:paperless_satchel/features/documents/presentation/document_page.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_button.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_page.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_page.dart';
import 'package:paperless_satchel/features/login/presentation/add_account_page.dart';
import 'package:paperless_satchel/features/login/presentation/login_page.dart';
import 'package:paperless_satchel/features/startup/presentation/loading_page.dart';
import 'package:paperless_satchel/features/startup/presentation/storage_error_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';
import 'package:paperless_satchel/l10n/pseudo_locale.dart';

import 'support/fake_accounts.dart';
import 'support/fake_app_directories.dart';
import 'support/fake_documents.dart';
import 'support/fake_field_names.dart';
import 'support/fake_saved_views.dart';
import 'support/fake_statistics.dart';
import 'support/fake_http_client.dart';
import 'support/fake_lock.dart';
import 'support/fake_secret_store.dart';
import 'support/fake_start.dart';
import 'support/fake_views.dart';
import 'support/pump_app.dart';
import 'support/window_size.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

void main() {
  late ProviderContainer container;

  Future<void> pump(
    WidgetTester tester,
    List<Override> overrides, {
    bool pseudo = false,
  }) async {
    container = ProviderContainer(retry: noRetry, overrides: overrides);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: SatchelApp(usePseudoLocale: pseudo),
      ),
    );
    await tester.pump();
  }

  group('the app', () {
    late FakeLock lock;

    setUp(() => lock = FakeLock());

    Future<void> pumpHome(WidgetTester tester, {bool pseudo = false}) async {
      await pump(tester, [
        startNotifierProvider.overrideWith(
          () => FakeStart(LoggedIn(fakeAccount('a'))),
        ),
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
        documentsOverride(),
        ...namesOverrides(),
        viewsOverride(),
        ...savedViewsOverrides(),
        statisticsOverride(),
        fieldNamesOverride(),
        lockNotifierProvider.overrideWith(() => lock),
      ], pseudo: pseudo);
      await tester.pumpAndSettle();
    }

    testWidgets('shows nothing while it is locked', (tester) async {
      lock = FakeLock(
        const AppLockState(period: LockPeriod.onStartup, locked: true),
      )..result = AuthResult.failed;
      await pumpHome(tester);
      expect(find.byType(LockPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
      lock.become(const AppLockState(period: LockPeriod.onStartup));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    MaterialApp app(WidgetTester tester) =>
        tester.widget<MaterialApp>(find.byType(MaterialApp));

    testWidgets('falls back to English for an unsupported device language', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('tlh')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await pumpHome(tester);

      final context = tester.element(find.byType(HomePage));
      expect(Localizations.localeOf(context), const Locale('en'));
    });

    testWidgets('can translate built-in Material text', (tester) async {
      await pumpHome(tester);

      final delegates = app(tester).localizationsDelegates!
          .whereType<LocalizationsDelegate<MaterialLocalizations>>();
      expect(delegates.any((d) => d.isSupported(const Locale('de'))), isTrue);
    });

    testWidgets('does not offer the pseudo-locale by default', (tester) async {
      await pumpHome(tester);

      expect(app(tester).supportedLocales, isNot(contains(pseudoLocale)));
    });

    testWidgets('can use the pseudo-locale in development', (tester) async {
      await pumpHome(tester, pseudo: true);

      expect(find.byType(RichText), findsWidgets);
      expect(
        tester.unlocalizedText(
          content: {
            ...fakeDocumentText,
            for (final view in fakeSavedViews) view.name,
            // Numbers of the statistics and the menu.
            '1,204', '12', '3', '42', '98,765',
          },
        ),
        isEmpty,
      );
    });

    for (final brightness in Brightness.values) {
      testWidgets('follows the device: ${brightness.name}', (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await pumpHome(tester);

        final theme = Theme.of(tester.element(find.byType(HomePage)));
        expect(theme.brightness, brightness);
        expect(theme.colorScheme.brightness, brightness);
      });
    }

    for (final (state, page) in <(StartState, Type)>[
      (const StartLoading(), LoadingPage),
      (const LoginNeeded(null), LoginPage),
      (const StorageFailed(updateNeeded: true), StorageErrorPage),
      (LoggedIn(fakeAccount('a')), HomePage),
    ]) {
      testWidgets('shows $page for ${state.runtimeType}', (tester) async {
        await pump(tester, [
          startNotifierProvider.overrideWith(() => FakeStart(state)),
          accountsNotifierProvider.overrideWith(() => FakeAccounts([])),
          lockNotifierProvider.overrideWith(() => lock),
        ]);
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(page), findsOneWidget);
      });
    }
  });

  group('with real storage,', () {
    late FakeSecretStore secrets;
    late FakeHttpClient server;
    late AppDirectories directories;

    /// Lets real files and the app go on until [done].
    Future<void> goOn(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(done(), isTrue, reason: 'It takes too long');
    }

    Future<void> waitFor(WidgetTester tester, Finder finder) async {
      await goOn(tester, () => finder.evaluate().isNotEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(finder, findsOneWidget);
    }

    /// The result of [future], which needs the app to go on.
    Future<T> result<T>(WidgetTester tester, Future<T> future) async {
      var done = false;
      unawaited(
        future.then((_) => done = true, onError: (Object _) => done = true),
      );
      await goOn(tester, () => done);
      return future;
    }

    Future<void> closeStore(
      WidgetTester tester,
      ProviderContainer container,
    ) async {
      final store = container.read(accountStoreProvider).value;
      if (store != null) await result(tester, store.close());
    }

    Future<void> pumpApp(WidgetTester tester) async {
      await pump(tester, [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async => directories),
        httpClientProvider.overrideWithValue(server),
      ]);
      final own = container;
      addTearDown(() => closeStore(tester, own));
    }

    Future<void> startApp(WidgetTester tester) async {
      secrets = FakeSecretStore();
      server = FakeHttpClient()..answer = paperlessAnswer;
      directories = fakeAppDirectories();
      await pumpApp(tester);
    }

    /// Keeps only what is stored.
    Future<void> restartApp(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await closeStore(tester, container);
      await pumpApp(tester);
      expect(find.byType(LoadingPage), findsOneWidget);
    }

    AccountsNotifier accounts() =>
        container.read(accountsNotifierProvider.notifier);

    Future<Account> logIn(WidgetTester tester, String username) async {
      final account = await result(
        tester,
        accounts().add(
          serverUrl: Uri.parse('https://docs.example.com'),
          username: username,
          token: 'token',
        ),
      );
      await waitFor(tester, find.byKey(ValueKey('home-${account.id}')));
      return account;
    }

    Future<void> openMenu(WidgetTester tester) async {
      // The stored view comes from real files.
      final loading = find.byType(CircularProgressIndicator);
      await goOn(tester, () => loading.evaluate().isEmpty);
      // After a login, the icon is in the main menu.
      final showMenu = find.byTooltip(_l10n.showMenu);
      if (showMenu.evaluate().isNotEmpty) {
        await tester.tap(showMenu);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip(_l10n.accounts));
      await tester.pumpAndSettle();
    }

    /// The app starts on the dashboard.
    Future<void> openDocuments(WidgetTester tester) async {
      final showMenu = find.byTooltip(_l10n.showMenu);
      await waitFor(tester, showMenu);
      await tester.tap(showMenu);
      // Not settling: the dashboard may be loading.
      final documents = find.descendant(
        of: find.byType(SidePanel),
        matching: find.text(_l10n.menuDocuments),
      );
      await waitFor(tester, documents);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(documents);
      await waitFor(tester, find.byType(DocumentsPage));
    }

    Future<void> openActions(WidgetTester tester, String username) async {
      await openMenu(tester);
      await tester.tap(find.byTooltip(_l10n.accountActions(username)));
      await tester.pumpAndSettle();
    }

    void expectLoginTo(String username) {
      expect(find.text('https://docs.example.com'), findsOneWidget);
      expect(find.text(username), findsOneWidget);
      expect(find.byType(HomePage, skipOffstage: false), findsNothing);
    }

    testWidgets('it loads, and asks for a login', (tester) async {
      await startApp(tester);
      expect(find.byType(LoadingPage), findsOneWidget);
      await waitFor(tester, find.byType(LoginPage));
    });

    testWidgets('logging out keeps address and username', (tester) async {
      await startApp(tester);
      await logIn(tester, 'anna');
      await openActions(tester, 'anna');
      await tester.tap(find.text(_l10n.logOut));
      await waitFor(tester, find.byType(LoginPage));
      expectLoginTo('anna');
    });

    testWidgets('the view of the browser is kept after a restart', (
      tester,
    ) async {
      await startApp(tester);
      tester.setWindow(phone);
      await logIn(tester, 'anna');
      await openDocuments(tester);
      // Saving them takes real time, which settling does not give.
      await waitFor(tester, find.text('Made-up bill'));
      await waitFor(
        tester,
        find.byTooltip(_l10n.documentsViewButton(_l10n.documentsViewCompact)),
      );
      await tester.tap(find.byType(DocumentsViewButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(_l10n.documentsViewList));
      await tester.pumpAndSettle();
      final list = find.byTooltip(
        _l10n.documentsViewButton(_l10n.documentsViewList),
      );
      expect(list, findsOneWidget);
      await restartApp(tester);
      await openDocuments(tester);
      await waitFor(tester, list);
    });

    testWidgets('a refused token keeps address and username', (tester) async {
      await startApp(tester);
      final account = await logIn(tester, 'anna');
      server.answer = (_) => answer(401, '{}');
      final client = await result(
        tester,
        container.read(apiClientProvider(account.id).future),
      );
      await expectLater(
        result(tester, client.get('documents/')),
        throwsA(isA<TokenRefusedException>()),
      );
      await waitFor(tester, find.byType(LoginPage));
      expectLoginTo('anna');

      server.answer = paperlessAnswer;
      await logIn(tester, 'anna');
    });

    testWidgets('switching shows the other account', (tester) async {
      await startApp(tester);
      final anna = await logIn(tester, 'anna');
      await logIn(tester, 'ben');
      await openMenu(tester);
      await tester.tap(find.text('anna'));
      await waitFor(tester, find.byKey(ValueKey('home-${anna.id}')));
      expect(find.text('ben', skipOffstage: false), findsNothing);
    });

    testWidgets('removing the account leads to login and to the others', (
      tester,
    ) async {
      await startApp(tester);
      final anna = await logIn(tester, 'anna');
      await logIn(tester, 'ben');
      await openActions(tester, 'ben');
      await tester.tap(find.text(_l10n.removeAccount));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, _l10n.removeAccount));
      await waitFor(tester, find.byType(LoginPage));
      expect(find.text('ben', skipOffstage: false), findsNothing);

      await openMenu(tester);
      await tester.tap(find.text('anna'));
      await waitFor(tester, find.byKey(ValueKey('home-${anna.id}')));
    });

    Finder field(String label) => find.widgetWithText(TextField, label);

    Future<void> typeLogin(
      WidgetTester tester, {
      String? username,
      String? address,
    }) async {
      if (address != null) {
        await tester.enterText(field(_l10n.serverAddressLabel), address);
      }
      if (username != null) {
        await tester.enterText(field(_l10n.usernameLabel), username);
      }
      await tester.enterText(field(_l10n.passwordLabel), 'secret');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, _l10n.loginTitle));
      await tester.pump();
    }

    Future<void> typeFirstLogin(WidgetTester tester) async {
      await waitFor(tester, find.byType(LoginPage));
      await typeLogin(tester, address: 'docs.example.com', username: 'anna');
      await waitFor(tester, find.byType(HomePage));
    }

    Future<void> openAddAccount(WidgetTester tester) async {
      await openMenu(tester);
      await tester.tap(find.text(_l10n.addAccount));
      await tester.pumpAndSettle();
      expect(find.byType(AddAccountPage), findsOneWidget);
    }

    Future<List<AccountStatus>> stored(WidgetTester tester) async {
      final state = await result(
        tester,
        container.read(accountsNotifierProvider.future),
      );
      return state.accounts;
    }

    testWidgets('a login lasts until the logout, and can be repeated', (
      tester,
    ) async {
      await startApp(tester);
      await typeFirstLogin(tester);
      final account = (await stored(tester)).single.account;

      await restartApp(tester);
      await waitFor(tester, find.byType(HomePage));

      await openActions(tester, 'anna');
      await tester.tap(find.text(_l10n.logOut));
      await waitFor(tester, find.byType(LoginPage));
      expectLoginTo('anna');

      await restartApp(tester);
      await waitFor(tester, find.byType(LoginPage));
      expectLoginTo('anna');
      await typeLogin(tester);
      await waitFor(tester, find.byType(HomePage));
      expect((await stored(tester)).single.account, account);
    });

    testWidgets('a login shows the documents of the server', (tester) async {
      await startApp(tester);
      await typeFirstLogin(tester);
      await openDocuments(tester);
      await waitFor(tester, find.text('Made-up bill'));
      await tester.tap(find.text('Made-up bill'));
      await waitFor(tester, find.byType(DocumentPage));
    });

    testWidgets('a token that is refused after the login leads to login', (
      tester,
    ) async {
      await startApp(tester);
      // What the dashboard asks for. The login itself works.
      const refused = ['/saved_views/', '/ui_settings/', '/statistics/'];
      server.answer = (request) => refused.any(request.url.path.endsWith)
          ? answer(401, '{}')
          : paperlessAnswer(request);
      await waitFor(tester, find.byType(LoginPage));
      await typeLogin(tester, address: 'docs.example.com', username: 'anna');
      await waitFor(tester, find.text(_l10n.loginAgain));
    });

    testWidgets('a wrong login stays on the login page', (tester) async {
      await startApp(tester);
      server.answer = (request) => request.method == 'GET'
          ? paperlessAnswer(request)
          : answer(400, '{}');
      await waitFor(tester, find.byType(LoginPage));
      await typeLogin(tester, address: 'docs.example.com', username: 'anna');
      await waitFor(tester, find.text(_l10n.loginErrorWrong));
      expect(await stored(tester), isEmpty);
    });

    testWidgets('a second account can be added', (tester) async {
      await startApp(tester);
      await typeFirstLogin(tester);
      await openAddAccount(tester);
      await typeLogin(tester, address: 'docs.example.com', username: 'ben');
      await goOn(tester, () => find.byType(AddAccountPage).evaluate().isEmpty);
      await waitFor(tester, find.byType(HomePage));
      expect(await stored(tester), hasLength(2));
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets('adding a second account can be cancelled', (tester) async {
      await startApp(tester);
      await typeFirstLogin(tester);
      await openDocuments(tester);
      // Saving them takes real time, which settling does not give.
      await waitFor(tester, find.text('Made-up bill'));
      server.answer = (_) => Completer<http.StreamedResponse>().future;
      await openAddAccount(tester);
      await typeLogin(tester, address: 'docs.example.com', username: 'ben');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(await stored(tester), hasLength(1));
    });

    testWidgets('adding the same account again leads back', (tester) async {
      await startApp(tester);
      await typeFirstLogin(tester);
      await openAddAccount(tester);
      await typeLogin(tester, address: 'docs.example.com', username: 'anna');
      await goOn(tester, () => find.byType(AddAccountPage).evaluate().isEmpty);
      expect(find.byType(HomePage), findsOneWidget);
      expect(await stored(tester), hasLength(1));
    });

    testWidgets('another account can be added while logged out', (
      tester,
    ) async {
      await startApp(tester);
      await typeFirstLogin(tester);
      await openActions(tester, 'anna');
      await tester.tap(find.text(_l10n.logOut));
      await waitFor(tester, find.byType(LoginPage));
      await openAddAccount(tester);
      await typeLogin(tester, address: 'docs.example.com', username: 'ben');
      await waitFor(tester, find.byType(HomePage));
      expect(await stored(tester), hasLength(2));
    });

    testWidgets('a failure can be tried again', (tester) async {
      await startApp(tester);
      secrets.failWhen = (_) => true;
      await waitFor(tester, find.byType(StorageErrorPage));
      secrets.failWhen = null;
      await tester.tap(find.text(_l10n.retry));
      await waitFor(tester, find.byType(LoginPage));
    });
  });
}
