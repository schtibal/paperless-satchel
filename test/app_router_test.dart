import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app_router.dart';
import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';

import 'support/fake_start.dart';

Account _account(String id) => Account(
  id: id,
  serverUrl: Uri.parse('https://docs.example.com'),
  username: id,
);

final _a = _account('a');
final _b = _account('b');

GoRoute _page(
  String path,
  String Function(GoRouterState state) text, [
  List<RouteBase> routes = const [],
]) => GoRoute(
  path: path,
  routes: routes,
  builder: (_, state) => Scaffold(body: Text(text(state))),
);

final _routes = [
  _page(AppPaths.loading, (_) => 'loading'),
  _page(AppPaths.login, (_) => 'login', [_page('add', (_) => 'add')]),
  _page(AppPaths.storageError, (_) => 'storage error'),
  _page(
    '${AppPaths.accountPattern}/${AppPaths.dashboard}',
    (s) => 'dashboard ${s.pathParameters['account']}',
  ),
  _page(AppPaths.accountPattern, (s) => 'home ${s.pathParameters['account']}', [
    _page(
      'doc/:doc',
      (s) => 'doc ${s.pathParameters['doc']} of ${s.pathParameters['account']}',
    ),
  ]),
];

void main() {
  late FakeStart start;
  late GoRouter router;

  Future<void> pumpRouter(WidgetTester tester, StartState state) async {
    start = FakeStart(state);
    final container = ProviderContainer(
      overrides: [
        startNotifierProvider.overrideWith(() => start),
        appRoutesProvider.overrideWithValue(_routes),
      ],
    );
    addTearDown(container.dispose);
    container.listen(startNotifierProvider, (_, _) {});
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (_, ref, _) {
            router = ref.watch(appRouterProvider);
            return MaterialApp.router(routerConfig: router);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> become(WidgetTester tester, StartState state) async {
    start.become(state);
    await tester.pumpAndSettle();
  }

  Future<void> go(WidgetTester tester, String path) async {
    router.go(path);
    await tester.pumpAndSettle();
  }

  Future<void> push(WidgetTester tester, String path) async {
    router.push(path).ignore();
    await tester.pumpAndSettle();
  }

  /// As the back button does. Returns whether a page handled it.
  Future<bool> back(WidgetTester tester) async {
    final handled = await router.routerDelegate.popRoute();
    await tester.pumpAndSettle();
    return handled;
  }

  /// Fails if anything else is there too, even below the top page.
  void expectOnly(String text) {
    final all = find.byType(Text, skipOffstage: false).evaluate();
    expect([for (final element in all) (element.widget as Text).data], [text]);
  }

  final states = <String, (StartState, String)>{
    'loading': (const StartLoading(), 'loading'),
    'no account': (const LoginNeeded(null), 'login'),
    'logged out': (LoginNeeded(_a), 'login'),
    'failure': (const StorageFailed(updateNeeded: false), 'storage error'),
    'update': (const StorageFailed(updateNeeded: true), 'storage error'),
    'logged in': (LoggedIn(_a), 'dashboard a'),
    'other account': (LoggedIn(_b), 'dashboard b'),
  };

  for (final MapEntry(key: name, value: (state, text)) in states.entries) {
    testWidgets('the first page for "$name"', (tester) async {
      await pumpRouter(tester, state);
      expectOnly(text);
    });

    for (final MapEntry(key: before, value: (old, _)) in states.entries) {
      testWidgets('a change from "$before" to "$name"', (tester) async {
        await pumpRouter(tester, old);
        await become(tester, state);
        expectOnly(text);
        expect(await back(tester), isFalse);
        expectOnly(text);
      });
    }
  }

  group('pages of an account', () {
    testWidgets('open, and lead back to the documents', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      await go(tester, '/accounts/a/doc/7');
      expect(find.text('doc 7 of a'), findsOneWidget);
      expect(await back(tester), isTrue);
      expectOnly('home a');
    });

    testWidgets('do not open for another account', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      await go(tester, '/accounts/b/doc/7');
      expectOnly('dashboard a');
    });

    testWidgets('cannot be pushed for another account', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      await push(tester, '/accounts/b/doc/7');
      expect(find.textContaining('of b', skipOffstage: false), findsNothing);
    });

    testWidgets('include the documents at the address of the account', (
      tester,
    ) async {
      await pumpRouter(tester, LoggedIn(_a));
      await go(tester, '/accounts/a');
      expectOnly('home a');
    });

    testWidgets('that do not exist lead to the dashboard', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      for (final path in ['/accounts/a/no', '/no', '/accounts', '/']) {
        await go(tester, path);
        expectOnly('dashboard a');
      }
    });

    testWidgets('do not include those of other states', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      for (final path in [AppPaths.login, AppPaths.loading]) {
        await go(tester, path);
        expectOnly('dashboard a');
      }
    });

    for (final open in [go, push]) {
      final how = open == push ? 'pushed' : 'opened';

      testWidgets('that were $how are left for another account', (
        tester,
      ) async {
        await pumpRouter(tester, LoggedIn(_a));
        await open(tester, '/accounts/a/doc/7');
        expect(find.text('doc 7 of a'), findsOneWidget);
        await become(tester, LoggedIn(_b));
        expectOnly('dashboard b');
        expect(await back(tester), isFalse);
        expectOnly('dashboard b');
      });

      testWidgets('that were $how are left when logging out', (tester) async {
        await pumpRouter(tester, LoggedIn(_a));
        await open(tester, '/accounts/a/doc/7');
        await become(tester, LoginNeeded(_a));
        expectOnly('login');
        expect(await back(tester), isFalse);

        await become(tester, LoggedIn(_a));
        expectOnly('dashboard a');
      });
    }
  });

  group('a page below the login page', () {
    testWidgets('opens, and leads back', (tester) async {
      await pumpRouter(tester, LoginNeeded(_a));
      await go(tester, '/login/add');
      expect(find.text('add'), findsOneWidget);
      expect(await back(tester), isTrue);
      expectOnly('login');
    });

    testWidgets('is left after a login', (tester) async {
      await pumpRouter(tester, LoginNeeded(_a));
      await go(tester, '/login/add');
      await become(tester, LoggedIn(_b));
      expectOnly('dashboard b');
    });

    testWidgets('does not open after a login', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      await go(tester, '/login/add');
      expectOnly('dashboard a');
    });

    testWidgets('that does not exist leads to the login page', (tester) async {
      await pumpRouter(tester, LoginNeeded(_a));
      await go(tester, '/login/no');
      expectOnly('login');
      await become(tester, LoggedIn(_a));
      expectOnly('dashboard a');
    });
  });

  group('a dialog', () {
    Future<void> openDialog(WidgetTester tester, String on) async {
      showDialog<void>(
        context: tester.element(find.text(on)),
        builder: (_) => const Dialog(child: Text('dialog')),
      ).ignore();
      await tester.pumpAndSettle();
      expect(find.text('dialog'), findsOneWidget);
    }

    testWidgets('closes when the account changes', (tester) async {
      await pumpRouter(tester, LoggedIn(_a));
      await openDialog(tester, 'dashboard a');
      await become(tester, LoggedIn(_b));
      expectOnly('dashboard b');
    });

    testWidgets('closes when the account to log in to changes', (tester) async {
      await pumpRouter(tester, LoginNeeded(_a));
      await openDialog(tester, 'login');
      await become(tester, LoginNeeded(_b));
      expectOnly('login');
    });
  });

  group('a link', () {
    for (final name in ['loading', 'no account', 'failure']) {
      testWidgets('opens after "$name"', (tester) async {
        await pumpRouter(tester, states[name]!.$1);
        await go(tester, '/accounts/a/doc/7');
        expectOnly(states[name]!.$2);
        await become(tester, LoginNeeded(_a));
        expectOnly('login');
        await become(tester, LoggedIn(_a));
        expect(find.text('doc 7 of a'), findsOneWidget);
      });
    }

    testWidgets('is dropped for another account', (tester) async {
      await pumpRouter(tester, const LoginNeeded(null));
      await go(tester, '/accounts/a/doc/7');
      await become(tester, LoggedIn(_b));
      expectOnly('dashboard b');
      await become(tester, LoggedIn(_a));
      expectOnly('dashboard a');
    });

    testWidgets('opens only once', (tester) async {
      await pumpRouter(tester, const LoginNeeded(null));
      await go(tester, '/accounts/a/doc/7');
      await become(tester, LoggedIn(_a));
      await become(tester, LoginNeeded(_a));
      await become(tester, LoggedIn(_a));
      expectOnly('dashboard a');
    });

    testWidgets('that does not exist leads to home', (tester) async {
      await pumpRouter(tester, const LoginNeeded(null));
      for (final path in ['/no', '/accounts/a/no']) {
        await go(tester, path);
        expectOnly('login');
      }
      await become(tester, LoggedIn(_a));
      expectOnly('dashboard a');
    });

    testWidgets('from the system is checked too', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = '/accounts/b/doc/7';
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      await pumpRouter(tester, LoggedIn(_a));
      expectOnly('dashboard a');
    });
  });
}
