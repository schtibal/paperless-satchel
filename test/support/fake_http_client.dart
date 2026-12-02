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

/// What a paperless-ngx server answers to the check, to a login, and to a request
/// for documents.
http.StreamedResponse paperlessAnswer(http.BaseRequest request) =>
    switch ((request.method, request.url.path)) {
      ('GET', final path) when path.endsWith('/api/documents/') => answer(
        200,
        '{"count":1,"next":null,"results":'
        '[{"id":7,"title":"Made-up bill","created":"2026-01-15",'
        '"modified":"2026-11-30T13:04:09.798525Z",'
        '"added":"2026-11-30T13:04:09Z",'
        '"correspondent":null,"document_type":null,"tags":[]}]}',
      ),
      ('GET', _) => answer(405, '{}', headers: {'allow': 'POST, OPTIONS'}),
      _ => answer(200, '{"token":"made-up-token"}'),
    };
