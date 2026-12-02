import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/storage/database_errors.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_http_client.dart';
import '../../support/fake_secret_store.dart';

void main() {
  late FakeHttpClient fake;
  late ProviderContainer container;

  setUp(() {
    final directories = fakeAppDirectories();
    fake = FakeHttpClient();
    container = ProviderContainer(
      overrides: [
        secretStoreProvider.overrideWithValue(FakeSecretStore()),
        appDirectoriesProvider.overrideWith((ref) async => directories),
        httpClientProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(() async {
      await container.read(accountStoreProvider).value?.close();
      container.dispose();
    });
  });

  AccountsNotifier accounts() =>
      container.read(accountsNotifierProvider.notifier);

  Future<String> logIn({String user = 'user', String token = 'token'}) async {
    final account = await accounts().add(
      serverUrl: Uri.parse('https://$user.example.com'),
      username: user,
      token: token,
    );
    return account.id;
  }

  Future<ApiClient> client(String id) =>
      container.read(apiClientProvider(id).future);

  String? sentToken() => fake.requests.last.headers['Authorization'];

  test('each account has its own server and token', () async {
    final a = await logIn(user: 'a', token: 'token-a');
    final b = await logIn(user: 'b', token: 'token-b');

    await (await client(a)).get('tags/');
    expect(fake.requests.last.url.host, 'a.example.com');
    expect(sentToken(), 'Token token-a');
    await (await client(b)).get('tags/');
    expect(fake.requests.last.url.host, 'b.example.com');
    expect(sentToken(), 'Token token-b');
  });

  test(
    'each account saves what its client receives in its own database',
    () async {
      final a = await logIn(user: 'a');
      final b = await logIn(user: 'b');
      fake.answer = (request) => answer(
        200,
        '{"count":1,"next":null,"results":'
        '[{"id":5,"name":"${request.url.host}","document_count":1}]}',
      );

      await (await client(a)).get('tags/');
      await (await client(b)).get('tags/');

      Future<String> savedName(String id) async {
        final database = await container.read(
          accountDatabaseProvider(id).future,
        );
        return (await database.select(database.knownTags).getSingle()).name;
      }

      expect(await savedName(a), 'a.example.com');
      expect(await savedName(b), 'b.example.com');
    },
  );

  test('a client requests what documents refer to', () async {
    final id = await logIn();
    fake.answer = (request) => answer(
      200,
      request.url.path.endsWith('/documents/')
          ? '{"count":1,"next":null,"results":[{"id":1,"tags":[5]}]}'
          : '{"count":0,"next":null,"results":[]}',
    );

    await (await client(id)).get('documents/');
    // The database works in an isolate of its own.
    for (var i = 0; i < 200 && fake.requests.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    final asked = fake.requests.last.url;
    expect(asked.path, endsWith('/api/tags/'));
    expect(asked.queryParameters['id__in'], '5');
  });

  test('there is no client for an unknown account', () async {
    await expectLater(client('x'), throwsA(isA<NotLoggedInException>()));
  });

  for (final watched in [true, false]) {
    final how = watched ? 'watched' : 'not watched';

    test('logging out cancels the requests of a client $how', () async {
      final id = await logIn();
      if (watched) container.listen(apiClientProvider(id), (_, _) {});
      fake.answer = (_) => Completer<http.StreamedResponse>().future;
      final old = await client(id);
      final result = expectLater(
        old.get('tags/'),
        throwsA(isA<RequestCancelledException>()),
      );

      await accounts().logOut(id);
      await result.timeout(const Duration(seconds: 2));
      await expectLater(
        old.get('tags/'),
        throwsA(isA<RequestCancelledException>()),
      );
      await expectLater(client(id), throwsA(isA<NotLoggedInException>()));
    });

    test('a new login replaces a client $how', () async {
      final id = await logIn();
      if (watched) container.listen(apiClientProvider(id), (_, _) {});
      await client(id);
      expect(await logIn(token: 'new-token'), id);

      await (await client(id)).get('tags/');
      expect(sentToken(), 'Token new-token');
    });
  }

  test('what happens to other accounts does not close a client', () async {
    final a = await logIn(user: 'a');
    final client = await container.read(apiClientProvider(a).future);
    final b = await logIn(user: 'b');
    await accounts().select(a);
    await accounts().logOut(b);

    await client.get('tags/');
  });

  test('a refused token is reported until the next login', () async {
    final a = await logIn(user: 'a');
    final b = await logIn(user: 'b');
    bool refused(String id) => container.read(tokenRefusedProvider(id));
    expect(refused(a), isFalse);

    fake.answer = (_) => answer(401, '{}');
    await expectLater(
      (await client(a)).get('tags/'),
      throwsA(isA<TokenRefusedException>()),
    );
    expect(refused(a), isTrue);
    expect(refused(b), isFalse);
    final state = await container.read(accountsNotifierProvider.future);
    expect(state.byId(a)!.loggedIn, isTrue, reason: 'nothing is deleted');

    await logIn(user: 'a');
    expect(refused(a), isFalse);
  });

  test('a logged-out account has no refused token', () async {
    final id = await logIn();
    fake.answer = (_) => answer(401, '{}');
    await expectLater(
      (await client(id)).get('tags/'),
      throwsA(isA<TokenRefusedException>()),
    );
    await accounts().logOut(id);
    expect(container.read(tokenRefusedProvider(id)), isFalse);
  });
}
