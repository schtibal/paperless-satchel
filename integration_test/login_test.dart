// Logs in to a fake server on the device, with its real secure storage, and
// deletes every account in the app it runs in. Run by hand, on an emulator that
// holds nothing of value:
// flutter test integration_test/login_test.dart -d <device>
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/app.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';

import '../tools/src/synthetic_pdf.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  Future<void> start(WidgetTester tester) async {
    container = ProviderContainer(retry: noRetry);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SatchelApp(),
      ),
    );
  }

  Future<void> stop(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await (await container.read(accountStoreProvider.future)).close();
    container.dispose();
  }

  Future<void> waitFor(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(finder, findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await waitFor(tester, finder);
    await tester.tap(finder);
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('log in, restart, log out, and log in again', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    var logins = 0;
    var previews = 0;
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      final response = request.response;
      response.headers.contentType = ContentType.json;
      if (request.uri.path == '/api/documents/') {
        response.write(
          '{"count":1,"next":null,"results":'
          '[{"id":7,"title":"Made-up bill","created":"2026-01-15",'
          '"modified":"2026-11-30T13:04:09.798525Z",'
          '"correspondent":null,"tags":[]}]}',
        );
      } else if (request.uri.path == '/api/documents/7/preview/') {
        previews++;
        response.headers.contentType = ContentType('application', 'pdf');
        response.add(
          buildPdf(
            title: 'Made-up bill',
            pages: [
              ['Made-up bill'],
              ['Second page'],
            ],
          ),
        );
      } else if (request.method == 'GET') {
        response.statusCode = HttpStatus.methodNotAllowed;
        response.headers.set('Allow', 'POST, OPTIONS');
        response.write('{}');
      } else if (body.contains('"right"')) {
        logins++;
        response.write('{"token":"made-up-token"}');
      } else {
        response.statusCode = HttpStatus.badRequest;
        response.write('{}');
      }
      await response.close();
    });

    final home = find.widgetWithText(AppBar, 'Documents');
    final login = find.widgetWithText(AppBar, 'Log in');
    Future<void> type(String label, String text) async {
      final field = find.widgetWithText(TextField, label);
      // Without it, text for a field that was disabled before gets lost.
      await tap(tester, field);
      await tester.enterText(field, text);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump(const Duration(seconds: 1));
    }

    final submit = find.widgetWithText(FilledButton, 'Log in');

    await start(tester);
    final accounts = container.read(accountsNotifierProvider.notifier);
    final before = await container.read(accountsNotifierProvider.future);
    for (final status in before.accounts) {
      await accounts.remove(status.account.id);
    }

    await waitFor(tester, login);
    await type('Server address', 'http://127.0.0.1:${server.port}');
    await type('Username', 'anna');
    await type('Password', 'wrong');
    await tap(tester, submit);
    await waitFor(tester, find.text('Username or password is wrong.'));
    expect(logins, 0);

    await type('Password', 'right');
    await tap(tester, submit);
    await waitFor(tester, home);
    expect(logins, 1);

    await tap(tester, find.text('Made-up bill'));
    await waitFor(tester, find.text('1 / 2'));
    expect(previews, 1);
    await tap(tester, find.byTooltip('Close document'));
    await waitFor(tester, home);

    await stop(tester);
    await start(tester);
    await waitFor(tester, home);

    // From the cache.
    await tap(tester, find.text('Made-up bill'));
    await waitFor(tester, find.text('1 / 2'));
    expect(previews, 1);
    await tap(tester, find.byTooltip('Close document'));
    await waitFor(tester, home);

    await tap(tester, find.byTooltip('Accounts'));
    await tap(tester, find.byTooltip('Actions for anna'));
    await tap(tester, find.text('Log out'));
    await waitFor(tester, login);

    await stop(tester);
    await start(tester);
    await waitFor(tester, login);
    expect(find.text('http://127.0.0.1:${server.port}'), findsOneWidget);
    expect(find.text('anna'), findsOneWidget);
    await type('Password', 'right');
    await tap(tester, submit);
    await waitFor(tester, home);
    expect(logins, 2);

    final state = await container.read(accountsNotifierProvider.future);
    await container
        .read(accountsNotifierProvider.notifier)
        .remove(state.accounts.single.account.id);
    await waitFor(tester, login);
    await stop(tester);
  });
}
