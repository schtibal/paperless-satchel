import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/login/data/login_service.dart';
import 'package:paperless_satchel/features/login/presentation/add_account_page.dart';
import 'package:paperless_satchel/features/login/presentation/login_form.dart';
import 'package:paperless_satchel/features/login/presentation/login_prefill.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../fake_login.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

void main() {
  late FakeLogin login;

  setUp(() => login = FakeLogin());

  Future<NavigatorState> pump(WidgetTester tester) async {
    await tester.pumpApp(
      const Scaffold(),
      overrides: [
        loginServiceProvider.overrideWithValue(login),
        loginPrefillProvider.overrideWithValue(
          const LoginPrefill(
            serverAddress: 'a.example',
            username: 'a',
            password: 'x',
          ),
        ),
      ],
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator
        .push(MaterialPageRoute<void>(builder: (_) => const AddAccountPage()))
        .ignore();
    await tester.pumpAndSettle();
    return navigator;
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(find.byType(FilledButton));
    await tester.pump();
  }

  testWidgets('has a form for another account', (tester) async {
    await pump(tester);
    expect(find.text(_l10n.addAccount), findsOneWidget);
    expect(tester.widget<LoginForm>(find.byType(LoginForm)).account, isNull);
  });

  testWidgets('closes after a login', (tester) async {
    final navigator = await pump(tester);
    await submit(tester);
    login.succeed();
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountPage), findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('closes nothing else when the router closed it first', (
    tester,
  ) async {
    final navigator = await pump(tester);
    navigator
        .push(MaterialPageRoute<void>(builder: (_) => const AddAccountPage()))
        .ignore();
    await tester.pumpAndSettle();
    await submit(tester);
    navigator.pop();
    login.store();
    login.succeed();
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountPage), findsOneWidget);
  });

  testWidgets('going back cancels', (tester) async {
    await pump(tester);
    await submit(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(AddAccountPage), findsNothing);
    expect(login.ended, isTrue);
  });

  testLayouts(() => const AddAccountPage());
}
