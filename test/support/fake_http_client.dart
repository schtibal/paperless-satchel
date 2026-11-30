import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Answers requests without a network, and remembers them.
class FakeHttpClient extends http.BaseClient {
  final requests = <http.BaseRequest>[];

  /// How many requests were aborted.
  int aborted = 0;

  FutureOr<http.StreamedResponse> Function(http.BaseRequest request) answer = (
    _,
  ) => http.StreamedResponse(Stream.value(utf8.encode('{}')), 200);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(abortTrigger.whenComplete(() => aborted++));
    }
    return answer(request);
  }
}

/// An answer with JSON, unless [headers] say otherwise.
http.StreamedResponse answer(
  int status,
  String body, {
  Map<String, String> headers = const {},
}) => http.StreamedResponse(
  Stream.value(utf8.encode(body)),
  status,
  headers: {'content-type': 'application/json', ...headers},
);

/// What a paperless-ngx server answers to the check and to a login.
http.StreamedResponse paperlessAnswer(http.BaseRequest request) =>
    request.method == 'GET'
    ? answer(405, '{}', headers: {'allow': 'POST, OPTIONS'})
    : answer(200, '{"token":"made-up-token"}');
