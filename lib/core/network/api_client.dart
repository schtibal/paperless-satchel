import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';

const _accept = 'application/json; version=10';
const _defaultTimeLimit = Duration(seconds: 30);

/// Segments that each end with a slash, as the API wants.
final _path = RegExp(r'^([A-Za-z0-9_-]+/)+$');

typedef JsonObject = Map<String, Object?>;

/// Hears how many bytes have been received, and of how many if that is known.
typedef OnProgress = void Function(int received, int? total);

/// What the server answered to a request with `GET`, for whoever keeps what it
/// holds.
class ApiAnswer {
  const ApiAnswer({
    required this.path,
    required this.query,
    required this.sent,
    this.json,
  });

  final String path;
  final Map<String, String> query;

  /// When the request was sent.
  final DateTime sent;

  /// Null when the server answered "not found".
  final JsonObject? json;
}

/// Hears every answer with JSON, and every "not found", before the caller gets
/// it. What it throws is ignored.
typedef AnswerListener = Future<void> Function(ApiAnswer answer);

/// What the server answered, whatever its status.
class ApiResponse {
  const ApiResponse(this.status, this.headers, this.bytes);

  final int status;

  /// By name in lower case.
  final Map<String, String> headers;

  final Uint8List bytes;

  bool get isJson =>
      headers['content-type']?.startsWith('application/json') ?? false;

  /// The JSON object in the answer.
  JsonObject get object {
    try {
      final json = jsonDecode(utf8.decode(bytes));
      if (json is JsonObject) return json;
    } on FormatException {
      // Not passed on, because its text repeats the answer.
    }
    throw const UnexpectedAnswerException();
  }
}

/// Sends requests to one server, and to no other: an address is always made from
/// the server's and a path, and redirects are not followed.
///
/// All failures are an [ApiException]. Nothing is sent again.
class ApiClient {
  ApiClient({
    required this.serverUrl,
    required http.Client httpClient,
    this._token,
    this._onTokenRefused,
    this._onAnswer,
    this.timeLimit = _defaultTimeLimit,
  }) : _http = httpClient;

  final Uri serverUrl;

  /// For a complete answer.
  final Duration timeLimit;

  final http.Client _http;
  final String? _token;
  final void Function()? _onTokenRefused;
  final AnswerListener? _onAnswer;
  final _pending = <Completer<ApiException>>{};
  bool _closed = false;

  Future<JsonObject> get(
    String path, {
    Map<String, String> query = const {},
    Future<void>? cancel,
  }) async {
    final sent = DateTime.now();
    final response = await send('GET', path, query: query, cancel: cancel);
    if (response.status == 404) {
      await _tell(ApiAnswer(path: path, query: query, sent: sent));
    }
    final json = success(response).object;
    await _tell(ApiAnswer(path: path, query: query, sent: sent, json: json));
    return json;
  }

  Future<void> _tell(ApiAnswer answer) async {
    try {
      await _onAnswer?.call(answer);
    } on Object {
      // What it would have saved is still shown.
    }
  }

  Future<JsonObject> post(
    String path,
    Object? body, {
    Future<void>? cancel,
  }) async {
    final response = await send('POST', path, body: body, cancel: cancel);
    return success(response).object;
  }

  /// A file whose type starts with [type], such as `image/`. One of another type
  /// is not received.
  ///
  /// It may take longer than the time limit, as long as data keeps coming.
  Future<Uint8List> getFile(
    String path, {
    required String type,
    Future<void>? cancel,
    OnProgress? onProgress,
  }) async {
    var received = 0;
    final response = success(
      await _exchange(
        'GET',
        path,
        cancel: cancel,
        onHeaders: (response) {
          if (!_isSuccess(response.statusCode)) return;
          if (!(response.headers['content-type']?.startsWith(type) ?? false)) {
            throw const WrongFileTypeException();
          }
          onProgress?.call(0, response.contentLength);
        },
        onData: (response, data) {
          if (!_isSuccess(response.statusCode)) return;
          received += data.length;
          onProgress?.call(received, response.contentLength);
        },
      ),
    );
    if (response.bytes.isEmpty) throw const UnexpectedAnswerException();
    return response.bytes;
  }

  /// One page of a list, counted from 1. A page after the last is a
  /// [NotFoundException].
  Future<ResultPage<T>> getPage<T>(
    String path, {
    required int page,
    required int pageSize,
    required T Function(JsonObject json) item,
    Map<String, String> query = const {},
    Future<void>? cancel,
  }) async {
    final json = await get(
      path,
      query: {...query, 'page': '$page', 'page_size': '$pageSize'},
      cancel: cancel,
    );
    return ResultPage.fromJson(json, item);
  }

  /// Sends a request, and returns the answer whatever its status.
  ///
  /// The [path] is relative to `api/` and ends with a slash. The request is given
  /// up when [cancel] completes, which must not be with an error.
  Future<ApiResponse> send(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
    Future<void>? cancel,
  }) => _exchange(method, path, query: query, body: body, cancel: cancel);

  /// With [onData], the time limit starts again whenever data comes. An exception
  /// that [onHeaders] throws ends the request.
  Future<ApiResponse> _exchange(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
    Future<void>? cancel,
    void Function(http.StreamedResponse response)? onHeaders,
    void Function(http.StreamedResponse response, List<int> data)? onData,
  }) async {
    if (_closed) throw const RequestCancelledException();

    final stop = Completer<ApiException>();
    void stopWith(ApiException reason) {
      if (!stop.isCompleted) stop.complete(reason);
    }

    final request = http.AbortableRequest(
      method,
      _address(path, query),
      abortTrigger: stop.future,
    )..followRedirects = false;
    request.headers['Accept'] = _accept;
    if (_token case final token?) {
      request.headers['Authorization'] = 'Token $token';
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }

    Timer startTimer() =>
        Timer(timeLimit, () => stopWith(const RequestTimeoutException()));
    var timer = startTimer();
    unawaited(cancel?.then((_) => stopWith(const RequestCancelledException())));
    _pending.add(stop);
    try {
      // Not left to the HTTP client, which cannot stop while it connects.
      return await Future.any([
        _receive(
          request,
          onHeaders: (response) => onHeaders?.call(response),
          onData: (response, data) {
            // Also called when there is nobody to wait for it any more.
            if (onData == null || stop.isCompleted) return;
            timer.cancel();
            timer = startTimer();
            onData(response, data);
          },
        ),
        stop.future.then((reason) => throw reason),
      ]);
    } finally {
      timer.cancel();
      _pending.remove(stop);
    }
  }

  /// Returns [response], or throws what its status means.
  ApiResponse success(ApiResponse response) {
    if (_isSuccess(response.status)) return response;
    if (response.status == 401 && _token != null && !_closed) {
      _onTokenRefused?.call();
    }
    throw switch (response.status) {
      401 when _token != null => const TokenRefusedException(),
      403 => const NoPermissionException(),
      404 => const NotFoundException(),
      406 => const UnsupportedVersionException(),
      429 => TooManyRequestsException(_wait(response)),
      >= 500 => const ServerErrorException(),
      _ => const UnexpectedAnswerException(),
    };
  }

  /// Cancels all requests, and refuses further ones.
  void close() {
    _closed = true;
    for (final stop in _pending) {
      if (!stop.isCompleted) stop.complete(const RequestCancelledException());
    }
  }

  Uri _address(String path, Map<String, String> query) {
    if (!_path.hasMatch(path)) {
      throw ArgumentError('Not a path below api/ that ends with a slash');
    }
    return serverUrl.replace(
      path: '${serverUrl.path}/api/$path',
      queryParameters: query.isEmpty ? null : query,
    );
  }

  Future<ApiResponse> _receive(
    http.BaseRequest request, {
    required void Function(http.StreamedResponse response) onHeaders,
    required void Function(http.StreamedResponse response, List<int> data)
    onData,
  }) async {
    try {
      final response = await _http.send(request);
      try {
        onHeaders(response);
      } on ApiException {
        // Closes the connection, which an abort does not do before someone
        // listens.
        response.stream.listen(null).cancel().ignore();
        rethrow;
      }
      final bytes = BytesBuilder(copy: false);
      await for (final data in response.stream) {
        bytes.add(data);
        onData(response, data);
      }
      return ApiResponse(
        response.statusCode,
        response.headers,
        bytes.takeBytes(),
      );
    } on TlsException catch (error) {
      throw _isAboutCertificate(error)
          ? const UntrustedCertificateException()
          : const NoConnectionException();
    } on http.ClientException {
      throw const NoConnectionException();
    } on IOException {
      throw const NoConnectionException();
    }
  }

  static bool _isSuccess(int status) => status >= 200 && status < 300;

  // Only the text tells. A handshake also fails when the port has no TLS.
  static bool _isAboutCertificate(TlsException error) =>
      '$error'.contains('CERTIFICATE');

  static Duration? _wait(ApiResponse response) {
    final seconds = int.tryParse(response.headers['retry-after'] ?? '');
    return seconds == null || seconds < 0 ? null : Duration(seconds: seconds);
  }
}
