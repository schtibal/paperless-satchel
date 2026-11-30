import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../tools/src/paperless_api.dart';

/// The trust of a client that only knows the authority in [certificates].
SecurityContext trustIn(Directory certificates) =>
    SecurityContext()
      ..setTrustedCertificates(p.join(certificates.path, 'authority.pem'));

/// The certificate [name] for a server.
SecurityContext certificateNamed(Directory certificates, String name) =>
    SecurityContext()
      ..useCertificateChain(p.join(certificates.path, '$name.pem'))
      ..usePrivateKey(p.join(certificates.path, '$name.key'));

/// Receives HTTPS on this computer, and passes requests on to a server over HTTP.
class TlsProxy {
  TlsProxy._(this._server, this._target);

  /// With [redirect], requests are answered with that address instead.
  static Future<TlsProxy> start(
    SecurityContext certificate, {
    required Uri target,
    Uri? redirect,
  }) async {
    final proxy = TlsProxy._(
      await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, certificate),
      target,
    );
    proxy._server.listen(
      (request) => unawaited(proxy._answer(request, redirect)),
      // Handshakes that the client gives up.
      onError: (Object _) {},
    );
    return proxy;
  }

  final HttpServer _server;
  final Uri _target;
  final _client = directHttpClient();

  /// How many requests arrived. A failed handshake is none.
  int requests = 0;

  /// The certificates are for this name, and not for its address.
  Uri get url => Uri.parse('https://localhost:${_server.port}');

  Future<void> close() async {
    _client.close(force: true);
    await _server.close(force: true);
  }

  Future<void> _answer(HttpRequest request, Uri? redirect) async {
    requests++;
    if (redirect != null) {
      await request.response.redirect(redirect.resolveUri(request.uri));
      return;
    }
    final onward = await _client.openUrl(
      request.method,
      _target.replace(path: request.uri.path, query: request.uri.query),
    );
    onward.followRedirects = false;
    for (final name in ['accept', 'authorization', 'content-type']) {
      if (request.headers.value(name) case final value?) {
        onward.headers.set(name, value);
      }
    }
    onward.headers.set('X-Forwarded-Proto', 'https');
    // The server takes a body of unknown length as empty.
    onward.contentLength = request.contentLength;
    await onward.addStream(request);
    final answer = await onward.close();
    request.response.statusCode = answer.statusCode;
    for (final name in ['content-type', 'allow', 'location', 'retry-after']) {
      if (answer.headers.value(name) case final value?) {
        request.response.headers.set(name, value);
      }
    }
    await request.response.addStream(answer);
    await request.response.close();
  }
}
