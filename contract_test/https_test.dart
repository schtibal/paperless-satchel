@Tags(['contract'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/network/server_api.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';

import '../tools/src/paperless_server.dart';
import '../tools/src/seed_data.dart';
import 'support/server.dart';
import 'support/tls_proxy.dart';

void main() {
  late http.Client httpClient;

  setUp(() {
    httpClient = createHttpClient(trust: trustIn(certificates));
    addTearDown(() => httpClient.close());
  });

  Future<TlsProxy> proxyWith(String certificate, {Uri? redirect}) async {
    final proxy = await TlsProxy.start(
      certificateNamed(certificates, certificate),
      target: serverUrl,
      redirect: redirect,
    );
    addTearDown(proxy.close);
    return proxy;
  }

  ApiClient clientFor(Uri server) => ApiClient(
    serverUrl: server,
    httpClient: httpClient,
    token: readerApi.token,
  );

  test('the app checks, logs in and reads a page over HTTPS', () async {
    final proxy = await proxyWith('valid');
    final api = ServerApi(serverUrl: proxy.url, httpClient: httpClient);
    await api.check();
    final token = await api.logIn(
      username: reader.name,
      password: reader.password,
    );
    final repository = DocumentsRepository(
      ApiClient(serverUrl: proxy.url, httpClient: httpClient, token: token),
    );

    final first = await repository.page(1, pageSize: 5);
    expect(first.count, readerDocumentCount);
    expect(first.hasNext, isTrue);
    final second = await repository.page(2, pageSize: 5);
    expect(second.items.toSet().intersection(first.items.toSet()), isEmpty);
    expect(proxy.requests, 4);
  });

  for (final certificate in [
    'expired',
    'wrong-host',
    'self-signed',
    'other-authority',
  ]) {
    test('the certificate "$certificate" is not trusted', () async {
      final proxy = await proxyWith(certificate);
      await expectLater(
        clientFor(proxy.url).get('documents/'),
        throwsA(isA<UntrustedCertificateException>()),
      );
      await expectLater(
        ServerApi(serverUrl: proxy.url, httpClient: httpClient).check(),
        throwsA(isA<UntrustedCertificateException>()),
      );
      expect(proxy.requests, 0, reason: 'nothing may be sent');
    });
  }

  test('without its authority, the valid certificate is not trusted', () async {
    final proxy = await proxyWith('valid');
    final plain = createHttpClient();
    addTearDown(plain.close);
    await expectLater(
      ServerApi(serverUrl: proxy.url, httpClient: plain).check(),
      throwsA(isA<UntrustedCertificateException>()),
    );
    expect(proxy.requests, 0);
  });

  test('a port without TLS is no connection', () async {
    await expectLater(
      clientFor(serverUrl.replace(scheme: 'https')).get('documents/'),
      throwsA(isA<NoConnectionException>()),
    );
  });

  group('a redirect', () {
    test('to another server sends it nothing', () async {
      final other = await proxyWith('valid');
      final proxy = await proxyWith('valid', redirect: other.url);
      await expectLater(
        clientFor(proxy.url).get('documents/'),
        throwsA(isA<UnexpectedAnswerException>()),
      );
      expect(proxy.requests, 1);
      expect(other.requests, 0);
    });

    test('from HTTPS to HTTP sends nothing', () async {
      final plain = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => plain.close(force: true));
      var received = 0;
      plain.listen((request) async {
        received++;
        await request.response.close();
      });
      final proxy = await proxyWith(
        'valid',
        redirect: Uri.parse('http://127.0.0.1:${plain.port}'),
      );
      await expectLater(
        clientFor(proxy.url).get('documents/'),
        throwsA(isA<UnexpectedAnswerException>()),
      );
      await expectLater(
        ServerApi(
          serverUrl: proxy.url,
          httpClient: httpClient,
        ).logIn(username: reader.name, password: reader.password),
        throwsA(isA<UnexpectedAnswerException>()),
      );
      expect(proxy.requests, 2);
      expect(received, 0);
    });
  });
}
