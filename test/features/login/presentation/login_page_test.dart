import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/login/presentation/login_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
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
  ];

  testWidgets('shows which account to log in to again', (tester) async {
    await tester.pumpApp(
      const LoginPage(),
      overrides: overrides(LoginNeeded(fakeAccount('a'))),
    );
    expect(find.text(_l10n.loginTitle), findsOneWidget);
    expect(find.text(_l10n.loginAgain), findsOneWidget);
    expect(find.text('https://docs.example.com/a'), findsOneWidget);
    expect(find.text('user-a'), findsOneWidget);
    expect(find.byType(AccountMenuButton), findsOneWidget);
  });

  testWidgets('shows no account when there is none', (tester) async {
    await tester.pumpApp(
      const LoginPage(),
      overrides: overrides(const LoginNeeded(null)),
    );
    expect(find.text(_l10n.loginTitle), findsOneWidget);
    expect(find.text(_l10n.loginPlaceholder), findsOneWidget);
    expect(find.text(_l10n.loginAgain), findsNothing);
    expect(find.text(_l10n.serverLabel), findsNothing);
  });

  testLayouts(
    () => const LoginPage(),
    overrides: () => overrides(LoginNeeded(fakeAccount('a'))),
    content: {'https://docs.example.com/a', 'user-a'},
  );
}
