import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/accounts/account.dart';
import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/features/login/data/login_service.dart';

import '../../../support/fake_app_directories.dart';
import '../../../support/fake_http_client.dart';
import '../../../support/fake_secret_store.dart';

void main() {
  late FakeHttpClient server;
  late FakeSecretStore secrets;
  late ProviderContainer container;

  setUp(() async {
    final directories = fakeAppDirectories();
    server = FakeHttpClient()..answer = paperlessAnswer;
    secrets = FakeSecretStore();
    container = ProviderContainer(
      overrides: [
        secretStoreProvider.overrideWithValue(secrets),
        appDirectoriesProvider.overrideWith((ref) async => directories),
        httpClientProvider.overrideWithValue(server),
      ],
    );
    addTearDown(() async {
      await (await container.read(accountStoreProvider.future)).close();
      container.dispose();
    });
    await container.read(accountsNotifierProvider.future);
  });

  Future<Account> logIn({Future<void>? cancel, void Function()? onStoring}) =>
      container
          .read(loginServiceProvider)
          .logIn(
            serverUrl: Uri.parse('https://example.com/paperless'),
            username: 'anna',
            password: 'secret',
            cancel: cancel,
            onStoring: onStoring,
          );

  Future<void> expectNothingStored() async {
    final state = await container.read(accountsNotifierProvider.future);
    expect(state.accounts, isEmpty);
    expect(secrets.values.keys, ['key.app']);
  }

  test('checks, logs in and stores the account', () async {
    final account = await logIn();
    expect(
      [for (final request in server.requests) request.method],
      ['GET', 'POST'],
    );
    for (final request in server.requests) {
      expect('${request.url}', 'https://example.com/paperless/api/token/');
      expect(request.headers, isNot(contains('Authorization')));
    }
    expect(jsonDecode((server.requests.last as http.Request).body), {
      'username': 'anna',
      'password': 'secret',
    });

    final state = await container.read(accountsNotifierProvider.future);
    expect(state.selected!.account, account);
    expect(state.selected!.loggedIn, isTrue);
    expect('${account.serverUrl}', 'https://example.com/paperless');
    expect(account.username, 'anna');
    expect(secrets.values['token.${account.id}'], 'made-up-token');
    expect(secrets.values.values, isNot(contains('secret')));
  });

  test('sends no password when the check fails', () async {
    server.answer = (_) => answer(200, '<html>');
    await expectLater(logIn(), throwsA(isA<NotPaperlessException>()));
    expect(server.requests.single.method, 'GET');
    await expectNothingStored();
  });

  test('sends no password without a connection', () async {
    server.answer = (_) => throw const SocketException('down');
    await expectLater(logIn(), throwsA(isA<NoConnectionException>()));
    expect(server.requests.single.method, 'GET');
    await expectNothingStored();
  });

  test('stores nothing after a wrong login', () async {
    server.answer = (request) =>
        request.method == 'GET' ? paperlessAnswer(request) : answer(400, '{}');
    var storing = false;
    await expectLater(
      logIn(onStoring: () => storing = true),
      throwsA(isA<WrongLoginException>()),
    );
    expect(storing, isFalse);
    await expectNothingStored();
  });

  for (final method in ['GET', 'POST']) {
    test('can be cancelled during the $method', () async {
      final cancel = Completer<void>();
      server.answer = (request) {
        if (request.method != method) return paperlessAnswer(request);
        cancel.complete();
        return Completer<http.StreamedResponse>().future;
      };
      await expectLater(
        logIn(cancel: cancel.future),
        throwsA(isA<RequestCancelledException>()),
      );
      expect(server.requests, hasLength(method == 'GET' ? 1 : 2));
      await expectNothingStored();
    });
  }

  test('stores nothing when cancelled as the token arrives', () async {
    final cancel = Completer<void>();
    server.answer = (request) {
      if (request.method == 'POST') cancel.complete();
      return paperlessAnswer(request);
    };
    await expectLater(
      logIn(cancel: cancel.future),
      throwsA(isA<RequestCancelledException>()),
    );
    await expectNothingStored();
  });

  test('says when it stores, and cannot be cancelled then', () async {
    final cancel = Completer<void>();
    final account = await logIn(
      cancel: cancel.future,
      onStoring: cancel.complete,
    );
    expect(secrets.values, contains('token.${account.id}'));
  });

  test('says when the account cannot be stored, and keeps nothing', () async {
    secrets.failWhen = (operation) => operation.startsWith('write token.');
    await expectLater(logIn(), throwsA(isA<AccountNotStoredException>()));
    await expectNothingStored();
  });

  test('says so too when storage does not open', () async {
    final broken = ProviderContainer(
      overrides: [
        httpClientProvider.overrideWithValue(server),
        accountStoreProvider.overrideWith(
          (ref) async => throw const FormatException(),
        ),
      ],
    );
    addTearDown(broken.dispose);
    await expectLater(
      broken
          .read(loginServiceProvider)
          .logIn(
            serverUrl: Uri.parse('https://example.com'),
            username: 'anna',
            password: 'secret',
          ),
      throwsA(isA<AccountNotStoredException>()),
    );
  });
}
