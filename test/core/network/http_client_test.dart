import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/http_client.dart';

void main() {
  late _RecordingClient client;
  SecurityContext? usedTrust;

  void create({SecurityContext? trust}) {
    client = _RecordingClient();
    HttpOverrides.runZoned(
      () => createHttpClient(trust: trust),
      createHttpClient: (context) {
        usedTrust = context;
        return client;
      },
    );
  }

  test('proxy settings in the environment are ignored', () {
    create();
    expect(client.proxy!(Uri.parse('https://docs.example.com')), 'DIRECT');
  });

  test('certificates are checked against the device or what is given', () {
    create();
    expect(usedTrust, isNull);

    final trust = SecurityContext();
    create(trust: trust);
    expect(usedTrust, trust);
  });
}

/// Fails on anything else, such as a callback that accepts certificates.
class _RecordingClient extends Fake implements HttpClient {
  String Function(Uri url)? proxy;

  @override
  set findProxy(String Function(Uri url)? value) => proxy = value;

  @override
  set connectionTimeout(Duration? value) {}
}
