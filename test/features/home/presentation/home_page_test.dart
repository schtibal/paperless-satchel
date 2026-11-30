import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/home/presentation/home_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

void main() {
  List<Override> overrides() => [
    accountsNotifierProvider.overrideWith(
      () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
    ),
  ];

  testWidgets('shows the app name, subtitle and account menu', (tester) async {
    await tester.pumpApp(const HomePage(), overrides: overrides());

    final l10n = await AppLocalizations.delegate.load(const Locale('en'));
    expect(find.text(l10n.appTitle), findsOneWidget);
    expect(find.text(l10n.appSubtitle), findsOneWidget);
    expect(find.byType(AccountMenuButton), findsOneWidget);
  });

  testWidgets('puts the title on the right in right-to-left layouts', (
    tester,
  ) async {
    Future<double> titleCenter(TextDirection direction) async {
      await tester.pumpApp(
        const HomePage(),
        textDirection: direction,
        overrides: overrides(),
      );
      return tester
          .getCenter(
            find.descendant(
              of: find.byType(AppBar),
              matching: find.byType(Text),
            ),
          )
          .dx;
    }

    final middle =
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2;
    expect(await titleCenter(TextDirection.ltr), lessThan(middle));
    expect(await titleCenter(TextDirection.rtl), greaterThan(middle));
  });

  testLayouts(() => const HomePage(), overrides: overrides);
}
