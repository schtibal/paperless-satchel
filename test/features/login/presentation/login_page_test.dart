import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_switch.dart';
import 'package:paperless_satchel/features/login/presentation/login_form.dart';
import 'package:paperless_satchel/features/login/presentation/login_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_device_auth.dart';
import '../../../support/fake_lock.dart';
import '../../../support/fake_start.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

void main() {
  List<Override> overrides(LoginNeeded state) => [
    startNotifierProvider.overrideWith(() => FakeStart(state)),
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a', loggedIn: false)], selectedId: 'a'),
    ),
    lockNotifierProvider.overrideWith(FakeLock.new),
    deviceAuthProvider.overrideWithValue(FakeDeviceAuth()),
  ];

  testWidgets('shows which account to log in to again', (tester) async {
    await tester.pumpApp(
      const LoginPage(),
      overrides: overrides(LoginNeeded(fakeAccount('a'))),
    );
    expect(find.widgetWithText(AppBar, _l10n.loginTitle), findsOneWidget);
    expect(find.text(_l10n.loginAgain), findsOneWidget);
    final form = tester.widget<LoginForm>(find.byType(LoginForm));
    expect(form.account, fakeAccount('a'));
    expect(find.text('https://docs.example.com/a'), findsOneWidget);
    expect(find.text('user-a'), findsOneWidget);
    expect(find.byType(AccountMenuButton), findsOneWidget);
  });

  testWidgets('shows no account when there is none', (tester) async {
    await tester.pumpApp(
      const LoginPage(),
      overrides: overrides(const LoginNeeded(null)),
    );
    expect(find.widgetWithText(AppBar, _l10n.loginTitle), findsOneWidget);
    final form = tester.widget<LoginForm>(find.byType(LoginForm));
    expect(form.account, isNull);
    expect(find.text(_l10n.loginAgain), findsNothing);
  });

  testWidgets('offers to lock the app', (tester) async {
    await tester.pumpApp(
      const LoginPage(),
      overrides: overrides(const LoginNeeded(null)),
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isFalse,
    );
    expect(find.byType(LockSwitch), findsOneWidget);
  });

  testWidgets('has a new form for another account', (tester) async {
    final start = FakeStart(LoginNeeded(fakeAccount('a')));
    await tester.pumpApp(
      const LoginPage(),
      overrides: [
        startNotifierProvider.overrideWith(() => start),
        accountsNotifierProvider.overrideWith(() => FakeAccounts([])),
        lockNotifierProvider.overrideWith(FakeLock.new),
        deviceAuthProvider.overrideWithValue(FakeDeviceAuth()),
      ],
    );
    await tester.enterText(find.byType(TextField).last, 'secret');
    start.become(LoginNeeded(fakeAccount('b')));
    await tester.pumpAndSettle();
    expect(find.text('user-b'), findsOneWidget);
    expect(find.text('user-a'), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller!.text,
      isEmpty,
    );
  });

  testLayouts(
    () => const LoginPage(),
    overrides: () => overrides(LoginNeeded(fakeAccount('a'))),
    content: {'https://docs.example.com/a', 'user-a'},
  );
}
