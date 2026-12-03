import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_start.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

Widget _page() =>
    Scaffold(appBar: AppBar(actions: const [AccountMenuButton()]));

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.account_circle_outlined));
  await tester.pumpAndSettle();
}

void main() {
  late FakeAccounts accounts;

  Future<void> pump(
    WidgetTester tester, [
    List<AccountStatus>? statuses,
    bool canKeepFiles = true,
  ]) async {
    accounts = FakeAccounts(
      statuses ?? [fakeStatus('a'), fakeStatus('b', loggedIn: false)],
      selectedId: 'a',
    );
    await tester.pumpApp(
      _page(),
      overrides: [
        accountsNotifierProvider.overrideWith(() => accounts),
        keepFilesAvailableProvider.overrideWith((ref) => canKeepFiles),
        startNotifierProvider.overrideWith(
          () => FakeStart(LoggedIn(fakeAccount('a'))),
        ),
      ],
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openActions(WidgetTester tester, String username) =>
      tap(tester, find.byTooltip(_l10n.accountActions(username)));

  Future<void> openRemoval(WidgetTester tester, String username) async {
    await openActions(tester, username);
    await tap(tester, find.text(_l10n.removeAccount));
  }

  testWidgets('is not there without accounts', (tester) async {
    await pump(tester, []);
    expect(find.byTooltip(_l10n.accounts), findsNothing);
  });

  testWidgets('lists the accounts, and marks the selected one', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(find.byTooltip(_l10n.accounts), findsOneWidget);
    await _open(tester);

    for (final id in ['a', 'b']) {
      expect(find.text('user-$id'), findsOneWidget);
      expect(find.text('https://docs.example.com/$id'), findsOneWidget);
      expect(
        tester
            .widget<ListTile>(find.widgetWithText(ListTile, 'user-$id'))
            .selected,
        id == 'a',
      );
    }
    expect(find.text(_l10n.accountLoggedOut), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('keeps clear of the system bar at the bottom', (tester) async {
    tester.view.padding = const FakeViewPadding(bottom: 100);
    addTearDown(tester.view.reset);
    await pump(tester);
    await _open(tester);

    final bottom = tester.getBottomLeft(find.byType(ListTile).last).dy;
    final screen = tester.view.physicalSize.height;
    expect(
      bottom * tester.view.devicePixelRatio,
      lessThanOrEqualTo(screen - 100),
    );
  });

  testWidgets('switches to the account that is tapped, and closes', (
    tester,
  ) async {
    await pump(tester);
    await _open(tester);
    await tap(tester, find.text('user-b'));
    expect(accounts.calls, ['select b']);
    expect(find.text('user-b'), findsNothing);
  });

  testWidgets('closes nothing else when the router closes it first', (
    tester,
  ) async {
    await pump(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(builder: (_) => _page())).ignore();
    await tester.pumpAndSettle();
    await _open(tester);
    accounts.during = navigator.pop;
    await tap(tester, find.text('user-b'));

    expect(navigator.canPop(), isTrue);
  });

  testWidgets('can leave opening the list to its owner', (tester) async {
    var pressed = 0;
    await tester.pumpApp(
      Scaffold(
        appBar: AppBar(
          actions: [AccountMenuButton(onPressed: () => pressed++)],
        ),
      ),
      overrides: [
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
      ],
    );
    await _open(tester);
    expect(pressed, 1);
    expect(find.byType(AccountList), findsNothing);
  });

  testWidgets('the list opens from any context below the navigator', (
    tester,
  ) async {
    await pump(tester);
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    showAccountList(navigator.context);
    await tester.pumpAndSettle();
    expect(find.byType(AccountList), findsOneWidget);
    await tap(tester, find.text('user-b'));
    expect(accounts.calls, ['select b']);
    expect(find.byType(AccountList), findsNothing);
  });

  testWidgets('tapping the selected account only closes', (tester) async {
    await pump(tester);
    await _open(tester);
    await tap(tester, find.text('user-a'));
    expect(accounts.calls, isEmpty);
    expect(find.text('user-a'), findsNothing);
  });

  testWidgets('says what the actions do', (tester) async {
    await pump(tester);
    await _open(tester);
    await openActions(tester, 'user-a');
    for (final text in [
      _l10n.logOut,
      _l10n.logOutHint,
      _l10n.logOutKeepFiles,
      _l10n.logOutKeepFilesHint,
      _l10n.removeAccount,
      _l10n.removeAccountHint,
    ]) {
      expect(find.text(text), findsOneWidget);
    }
  });

  testWidgets('logs out without a question', (tester) async {
    await pump(tester);
    await _open(tester);
    await openActions(tester, 'user-a');
    await tap(tester, find.text(_l10n.logOut));
    expect(accounts.calls, ['logOut a']);
  });

  testWidgets('logs out and keeps files', (tester) async {
    await pump(tester);
    await _open(tester);
    await openActions(tester, 'user-a');
    await tap(tester, find.text(_l10n.logOutKeepFiles));
    expect(accounts.calls, ['logOut a, keep files']);
  });

  testWidgets('does not offer to keep files where that cannot be', (
    tester,
  ) async {
    await pump(tester, null, false);
    await _open(tester);
    await openActions(tester, 'user-a');
    expect(find.text(_l10n.logOut), findsOneWidget);
    expect(find.text(_l10n.logOutKeepFiles), findsNothing);
  });

  testWidgets('cannot log out of an account that is logged out', (
    tester,
  ) async {
    await pump(tester);
    await _open(tester);
    await openActions(tester, 'user-b');
    expect(find.text(_l10n.logOut), findsNothing);
    expect(find.text(_l10n.logOutKeepFiles), findsNothing);
    expect(find.text(_l10n.removeAccount), findsOneWidget);
  });

  testWidgets('removes an account once that is confirmed', (tester) async {
    await pump(tester);
    await _open(tester);
    await openRemoval(tester, 'user-b');
    expect(accounts.calls, isEmpty);
    expect(find.text(_l10n.removeAccountQuestion), findsOneWidget);
    expect(find.text(_l10n.removeAccountText('user-b')), findsOneWidget);

    await tap(tester, find.widgetWithText(TextButton, _l10n.removeAccount));
    expect(accounts.calls, ['remove b']);
    expect(find.text(_l10n.removeAccountQuestion), findsNothing);
  });

  testWidgets('removes nothing when that is cancelled', (tester) async {
    await pump(tester);
    await _open(tester);
    await openRemoval(tester, 'user-a');
    await tap(tester, find.text(_l10n.cancel));
    expect(accounts.calls, isEmpty);

    await openRemoval(tester, 'user-a');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(accounts.calls, isEmpty);
    expect(find.text('user-a'), findsOneWidget);
  });

  group('adding an account', () {
    for (final (state, path) in <(StartState, String?)>[
      (LoggedIn(fakeAccount('a')), '/accounts/a/add'),
      (LoginNeeded(fakeAccount('a')), '/login/add'),
      (const LoginNeeded(null), '/login/add'),
      (const StorageFailed(updateNeeded: false), null),
    ]) {
      testWidgets('for ${state.runtimeType} leads to $path', (tester) async {
        final router = GoRouter(
          routes: [
            GoRoute(path: '/', builder: (_, _) => _page()),
            GoRoute(path: '/:rest(.*)', builder: (_, _) => const SizedBox()),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              accountsNotifierProvider.overrideWith(
                () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
              ),
              startNotifierProvider.overrideWith(() => FakeStart(state)),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: const [AppLocalizations.delegate],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await _open(tester);
        if (path == null) {
          expect(find.text(_l10n.addAccount), findsNothing);
          return;
        }
        await tap(tester, find.text(_l10n.addAccount));
        expect('${router.routeInformationProvider.value.uri}', path);
        expect(find.text('user-a'), findsNothing);
      });
    }
  });

  group('when it fails, says so and stays open:', () {
    final actions = <String, Future<void> Function(WidgetTester tester)>{
      'switching': (tester) => tap(tester, find.text('user-b')),
      'logging out': (tester) async {
        await openActions(tester, 'user-a');
        await tap(tester, find.text(_l10n.logOut));
      },
      'logging out and keeping files': (tester) async {
        await openActions(tester, 'user-a');
        await tap(tester, find.text(_l10n.logOutKeepFiles));
      },
      'removing': (tester) async {
        await openRemoval(tester, 'user-a');
        await tap(tester, find.widgetWithText(TextButton, _l10n.removeAccount));
      },
    };
    for (final MapEntry(key: name, value: action) in actions.entries) {
      testWidgets(name, (tester) async {
        await pump(tester);
        accounts.error = Exception('private');
        await _open(tester);
        expect(find.text(_l10n.accountChangeFailed), findsNothing);
        await action(tester);
        expect(accounts.calls, hasLength(1));
        expect(find.text(_l10n.accountChangeFailed), findsOneWidget);
        expect(find.text('user-a'), findsOneWidget);
        expect(find.textContaining('private'), findsNothing);

        accounts.error = null;
        await tap(tester, find.text('user-b'));
        expect(find.text('user-b'), findsNothing);
      });
    }
  });

  group('the list', () {
    testLayouts(
      _page,
      open: _open,
      overrides: () => [
        startNotifierProvider.overrideWith(
          () => FakeStart(LoggedIn(fakeAccount('a'))),
        ),
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([
            fakeStatus('a'),
            for (final id in ['b', 'c', 'd', 'e'])
              fakeStatus(id, loggedIn: false),
          ], selectedId: 'a'),
        ),
      ],
      content: {
        for (final id in ['a', 'b', 'c', 'd', 'e']) ...[
          'user-$id',
          'https://docs.example.com/$id',
        ],
      },
    );
  });

  group('the actions', () {
    testLayouts(
      _page,
      open: (tester) async {
        await _open(tester);
        await tap(tester, find.byIcon(Icons.more_vert).first);
      },
      overrides: () => [
        keepFilesAvailableProvider.overrideWith((ref) => true),
        startNotifierProvider.overrideWith(
          () => FakeStart(LoggedIn(fakeAccount('a'))),
        ),
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
      ],
      content: {'user-a', 'https://docs.example.com/a'},
    );
  });

  group('the question', () {
    testLayouts(
      _page,
      open: (tester) async {
        await _open(tester);
        await tap(tester, find.byIcon(Icons.more_vert).first);
        await tap(tester, find.byIcon(Icons.delete_outline));
      },
      overrides: () => [
        startNotifierProvider.overrideWith(
          () => FakeStart(LoggedIn(fakeAccount('a'))),
        ),
        accountsNotifierProvider.overrideWith(
          () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
        ),
      ],
      content: {'user-a', 'https://docs.example.com/a'},
    );
  });
}
