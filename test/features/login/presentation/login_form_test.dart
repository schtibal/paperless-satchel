import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/login/data/login_service.dart';
import 'package:paperless_satchel/features/login/presentation/login_form.dart';
import 'package:paperless_satchel/features/login/presentation/login_prefill.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_accounts.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';
import '../fake_login.dart';

final AppLocalizations _l10n = AppLocalizationsEn();

Widget _page([Account? account, VoidCallback? onDone]) => Scaffold(
  body: ListView(
    children: [LoginForm(account: account, onDone: onDone)],
  ),
);

void main() {
  late FakeLogin login;
  late int done;

  setUp(() {
    login = FakeLogin();
    done = 0;
  });

  List<Override> overrides([LoginPrefill prefill = const LoginPrefill()]) => [
    loginServiceProvider.overrideWithValue(login),
    loginPrefillProvider.overrideWithValue(prefill),
  ];

  Future<void> pump(
    WidgetTester tester, {
    Account? account,
    LoginPrefill prefill = const LoginPrefill(),
  }) => tester.pumpApp(
    _page(account, () => done++),
    overrides: overrides(prefill),
  );

  Finder field(String label) => find.widgetWithText(TextField, label);
  Finder button(String text) => find.widgetWithText(FilledButton, text);
  final cancel = find.widgetWithText(TextButton, _l10n.cancel);

  String text(WidgetTester tester, String label) =>
      tester.widget<TextField>(field(label)).controller!.text;

  Future<void> fill(
    WidgetTester tester, {
    String server = 'docs.example.com',
    String username = 'anna',
    String password = 'secret',
  }) async {
    await tester.enterText(field(_l10n.serverAddressLabel), server);
    await tester.enterText(field(_l10n.usernameLabel), username);
    await tester.enterText(field(_l10n.passwordLabel), password);
    await tester.pump();
  }

  Future<void> submit(WidgetTester tester) async {
    await tester.tap(button(_l10n.loginTitle));
    await tester.pump();
  }

  group('what is sent', () {
    testWidgets('uses HTTPS without a scheme', (tester) async {
      await pump(tester);
      await fill(tester);
      await submit(tester);
      expect(login.calls, [
        (Uri.parse('https://docs.example.com'), 'anna', 'secret'),
      ]);
    });

    testWidgets('keeps the sub-path, and spaces in the password only', (
      tester,
    ) async {
      await pump(tester);
      await fill(
        tester,
        server: ' https://example.com/paperless/ ',
        username: ' anna ',
        password: ' secret ',
      );
      await submit(tester);
      expect(login.calls, [
        (Uri.parse('https://example.com/paperless'), 'anna', ' secret '),
      ]);
    });

    testWidgets('can be sent from the keyboard', (tester) async {
      await pump(tester);
      await fill(tester);
      await tester.showKeyboard(field(_l10n.passwordLabel));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(login.calls, hasLength(1));
    });
  });

  group('is not sent', () {
    for (final (name, server, username, password, message) in [
      ('without an address', ' ', 'anna', 'x', _l10n.enterServerAddress),
      ('with a wrong address', 'ftp://a', 'a', 'x', _l10n.enterServerAddress),
      ('without a username', 'a.example', ' ', 'x', _l10n.enterUsername),
      ('without a password', 'a.example', 'a', '', _l10n.enterPassword),
    ]) {
      testWidgets(name, (tester) async {
        await pump(tester);
        await fill(
          tester,
          server: server,
          username: username,
          password: password,
        );
        expect(find.text(message), findsNothing);
        await submit(tester);
        expect(find.text(message), findsOneWidget);
        expect(login.calls, isEmpty);

        await fill(tester);
        await submit(tester);
        expect(find.text(message), findsNothing);
        expect(login.calls, hasLength(1));
      });
    }

    testWidgets('twice by two quick taps', (tester) async {
      await pump(tester);
      await fill(tester);
      await tester.tap(button(_l10n.loginTitle));
      await tester.tap(button(_l10n.loginTitle));
      await tester.pump();
      expect(login.calls, hasLength(1));
    });

    testWidgets('a second time while it runs', (tester) async {
      await pump(tester);
      await fill(tester);
      await submit(tester);
      expect(button(_l10n.loginTitle), findsNothing);
      for (final label in [_l10n.serverAddressLabel, _l10n.passwordLabel]) {
        expect(tester.widget<TextField>(field(label)).enabled, isFalse);
      }
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(login.calls, hasLength(1));
    });
  });

  group('plain HTTP', () {
    testWidgets('gets a warning as it is typed', (tester) async {
      await pump(tester);
      for (final (server, warns) in [
        ('http://a.example', true),
        ('https://a.example', false),
        ('HTTP://a.example:8000/x', true),
        ('a.example', false),
        ('http://', false),
      ]) {
        await tester.enterText(field(_l10n.serverAddressLabel), server);
        await tester.pump();
        expect(
          find.text(_l10n.plainHttpWarning),
          warns ? findsOneWidget : findsNothing,
          reason: server,
        );
      }
    });

    testWidgets('gets a warning when it is filled in', (tester) async {
      await pump(
        tester,
        prefill: const LoginPrefill(serverAddress: 'http://a.example'),
      );
      expect(find.text(_l10n.plainHttpWarning), findsOneWidget);
    });

    testWidgets('is allowed', (tester) async {
      await pump(tester);
      await fill(tester, server: 'http://a.example');
      await submit(tester);
      expect(login.calls.single.$1, Uri.parse('http://a.example'));
    });
  });

  group('while it runs', () {
    Future<void> start(WidgetTester tester) async {
      await pump(tester);
      await fill(tester);
      await submit(tester);
    }

    testWidgets('that is read out', (tester) async {
      await start(tester);
      expect(find.bySemanticsLabel(_l10n.loggingIn), findsOneWidget);
    });

    testWidgets('it can be cancelled, and tried again', (tester) async {
      await start(tester);
      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(login.ended, isTrue);
      expect(done, 0);
      expect(text(tester, _l10n.passwordLabel), 'secret');
      await submit(tester);
      expect(login.calls, hasLength(2));
    });

    testWidgets('it can no longer be cancelled once it is stored', (
      tester,
    ) async {
      await start(tester);
      expect(cancel, findsOneWidget);
      login.store();
      await tester.pump();
      expect(tester.widget<TextButton>(cancel).enabled, isFalse);
    });

    testWidgets('cancelling twice, and then leaving, is harmless', (
      tester,
    ) async {
      await start(tester);
      login.ignoreCancel = true;
      await tester.tap(cancel);
      await tester.tap(cancel);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      login.fail(const RequestCancelledException());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaving cancels it', (tester) async {
      await start(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(login.ended, isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('leaving while it is stored does not disturb it', (
      tester,
    ) async {
      await start(tester);
      login.store();
      await tester.pumpWidget(const SizedBox());
      login.succeed();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a login empties the password, and is reported', (tester) async {
    await pump(tester);
    await fill(tester);
    final password = tester
        .widget<TextField>(field(_l10n.passwordLabel))
        .controller!;
    await submit(tester);
    expect(done, 0);
    login.succeed();
    await tester.pump();
    expect(done, 1);
    expect(password.text, isEmpty);
  });

  testWidgets('an error is shown and read out, until the next try', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await fill(tester);
    await submit(tester);
    login.fail(const WrongLoginException());
    await tester.pumpAndSettle();
    final error = find.text(_l10n.loginErrorWrong);
    expect(error, findsOneWidget);
    expect(tester.getSemantics(error), isSemantics(isLiveRegion: true));
    expect(text(tester, _l10n.passwordLabel), 'secret');
    expect(done, 0);

    await submit(tester);
    expect(error, findsNothing);
    semantics.dispose();
  });

  testWidgets('an untrusted certificate leaves no way to continue', (
    tester,
  ) async {
    await pump(tester);
    await fill(tester);
    await submit(tester);
    login.fail(const UntrustedCertificateException());
    await tester.pumpAndSettle();
    expect(find.text(_l10n.loginErrorCertificate), findsOneWidget);
    final buttons = find.byWidgetPredicate((w) => w is ButtonStyleButton);
    // To log in, and to show the password.
    expect(buttons, findsNWidgets(2));
  });

  group('is filled in', () {
    testWidgets('for an account to log in to again', (tester) async {
      await pump(
        tester,
        account: fakeAccount('a'),
        prefill: const LoginPrefill(
          serverAddress: 'other',
          username: 'other',
          password: 'other',
        ),
      );
      expect(
        text(tester, _l10n.serverAddressLabel),
        'https://docs.example.com/a',
      );
      expect(text(tester, _l10n.usernameLabel), 'user-a');
      expect(text(tester, _l10n.passwordLabel), isEmpty);
    });

    testWidgets('with the prefill', (tester) async {
      await pump(
        tester,
        prefill: const LoginPrefill(
          serverAddress: 'a.example',
          username: 'anna',
          password: 'x',
        ),
      );
      expect(text(tester, _l10n.serverAddressLabel), 'a.example');
      expect(text(tester, _l10n.usernameLabel), 'anna');
      expect(text(tester, _l10n.passwordLabel), 'x');
    });
  });

  group('the password', () {
    TextField password(WidgetTester tester) =>
        tester.widget(field(_l10n.passwordLabel));

    testWidgets('is hidden, and can be shown', (tester) async {
      await pump(tester);
      expect(password(tester).obscureText, isTrue);
      await tester.tap(find.byTooltip(_l10n.showPassword));
      await tester.pump();
      expect(password(tester).obscureText, isFalse);
      await tester.tap(find.byTooltip(_l10n.hidePassword));
      await tester.pump();
      expect(password(tester).obscureText, isTrue);
    });

    testWidgets('is hidden again while a login runs', (tester) async {
      await pump(tester);
      await fill(tester);
      await tester.tap(find.byTooltip(_l10n.showPassword));
      await submit(tester);
      expect(password(tester).obscureText, isTrue);
    });

    testWidgets('is not learned by the keyboard or saved', (tester) async {
      await pump(tester);
      expect(password(tester).enableSuggestions, isFalse);
      expect(password(tester).autocorrect, isFalse);
      for (final widget in tester.widgetList<TextField>(
        find.byType(TextField),
      )) {
        expect(widget.restorationId, isNull);
      }
    });
  });

  group('the device is asked to save the login', () {
    /// What was asked, with whether to save.
    List<Object?> asked(WidgetTester tester) => [
      for (final call in tester.testTextInput.log)
        if (call.method == 'TextInput.finishAutofillContext') call.arguments,
    ];

    testWidgets('when the server accepted it', (tester) async {
      await pump(tester);
      await fill(tester);
      await submit(tester);
      expect(asked(tester), isEmpty);
      login.store();
      expect(asked(tester), [true]);
    });

    testWidgets('but not when it failed or was left', (tester) async {
      await pump(tester);
      await fill(tester);
      await submit(tester);
      login.fail(const WrongLoginException());
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
      expect(asked(tester), isNot(contains(true)));
    });
  });

  testWidgets('offers autofill', (tester) async {
    await pump(tester);
    Iterable<String>? hints(String label) =>
        tester.widget<TextField>(field(label)).autofillHints;
    expect(hints(_l10n.serverAddressLabel), [AutofillHints.url]);
    expect(hints(_l10n.usernameLabel), [AutofillHints.username]);
    expect(hints(_l10n.passwordLabel), [AutofillHints.password]);
    expect(find.byType(AutofillGroup), findsOneWidget);
  });

  group('empty', () {
    testLayouts(_page, overrides: overrides);
  });

  group('with a warning and an error', () {
    testLayouts(
      _page,
      overrides: () => overrides(
        const LoginPrefill(
          serverAddress: 'http://a.example',
          username: 'a',
          password: 'x',
        ),
      ),
      open: (tester) async {
        Future<void> tap(Finder finder) async {
          await tester.scrollUntilVisible(
            finder,
            100,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.ensureVisible(finder);
          await tester.pump();
          await tester.tap(finder);
        }

        await tap(find.byType(FilledButton));
        await tester.pump();
        login.fail(const TooManyRequestsException(Duration(seconds: 42)));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.error_outline), findsOneWidget);
      },
    );
  });

  group('running', () {
    testLayouts(
      _page,
      overrides: () => overrides(
        const LoginPrefill(
          serverAddress: 'a.example',
          username: 'a',
          password: 'x',
        ),
      ),
      open: (tester) async {
        await tester.scrollUntilVisible(
          find.byType(FilledButton),
          100,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.byType(FilledButton));
        await tester.pump();
        await tester.tap(find.byType(FilledButton));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      },
    );
  });
}
