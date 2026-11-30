import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/start_state.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/startup/presentation/loading_page.dart';
import 'package:paperless_satchel/features/startup/presentation/storage_error_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/fake_start.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

void main() {
  group('the loading page', () {
    testWidgets('is read out', (tester) async {
      await tester.pumpApp(const LoadingPage(), settle: false);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.bySemanticsLabel(_l10n.loading), findsOneWidget);
    });

    testLayouts(() => const LoadingPage(), settle: false);
  });

  group('the storage error page', () {
    late FakeStart start;

    Future<void> pump(WidgetTester tester, {required bool updateNeeded}) {
      start = FakeStart(StorageFailed(updateNeeded: updateNeeded));
      return tester.pumpApp(
        const StorageErrorPage(),
        overrides: [
          startNotifierProvider.overrideWith(() => start),
          accountsNotifierProvider.overrideWith(
            () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
          ),
        ],
      );
    }

    testWidgets('says what happened, and can try again', (tester) async {
      await pump(tester, updateNeeded: false);
      expect(find.text(_l10n.storageErrorTitle), findsOneWidget);
      expect(find.text(_l10n.storageErrorText), findsOneWidget);

      await tester.tap(find.text(_l10n.retry));
      expect(start.retries, 1);
    });

    testWidgets('asks for an update', (tester) async {
      await pump(tester, updateNeeded: true);
      expect(find.text(_l10n.updateNeededTitle), findsOneWidget);
      expect(find.text(_l10n.updateNeededText), findsOneWidget);
      expect(find.text(_l10n.storageErrorText), findsNothing);
      expect(find.text(_l10n.retry), findsNothing);
    });

    testWidgets('has the account menu', (tester) async {
      await pump(tester, updateNeeded: false);
      expect(find.byType(AccountMenuButton), findsOneWidget);
    });

    for (final updateNeeded in [false, true]) {
      group('with updateNeeded $updateNeeded', () {
        testLayouts(
          () => const StorageErrorPage(),
          overrides: () => [
            startNotifierProvider.overrideWith(
              () => FakeStart(StorageFailed(updateNeeded: updateNeeded)),
            ),
            accountsNotifierProvider.overrideWith(
              () => FakeAccounts([fakeStatus('a')], selectedId: 'a'),
            ),
          ],
        );
      });
    }
  });
}
