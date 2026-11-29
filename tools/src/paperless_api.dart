import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// What the server answered.
class ApiResponse {
  const ApiResponse(this.status, this.headers, this.bytes);

  final int status;
  final HttpHeaders headers;
  final Uint8List bytes;

  String get text => utf8.decode(bytes, allowMalformed: true);
  Object? get json => jsonDecode(text);
  Map<String, Object?> get object => json! as Map<String, Object?>;
  List<Object?> get list => json! as List<Object?>;

  /// The items on a page of results.
  List<Map<String, Object?>> get results =>
      (object['results']! as List<Object?>).cast<Map<String, Object?>>();
}

/// A client that ignores proxy settings. These servers are on this computer, and
/// their tokens must not go anywhere else.
HttpClient directHttpClient() => HttpClient()
  ..findProxy = ((_) => 'DIRECT')
  ..connectionTimeout = const Duration(seconds: 10);

/// A minimal client for the test server, so that building data and testing the
/// server do not depend on the app.
class PaperlessApi {
  PaperlessApi(this.base, {this.token, this.version = 10});

  final Uri base;
  final String? token;

  /// The API version to ask for, or null to leave that to the server.
  final int? version;

  Future<ApiResponse> get(String path, [Map<String, String>? query]) =>
      _send('GET', path, query: query);

  Future<ApiResponse> post(String path, Object? body) =>
      _send('POST', path, body: body);

  Future<ApiResponse> patch(String path, Object? body) =>
      _send('PATCH', path, body: body);

  Future<ApiResponse> delete(String path) => _send('DELETE', path);

  /// Returns a token for this user. Throws if the login is refused.
  Future<String> login(String name, String password) async {
    final response = await post('token/', {
      'username': name,
      'password': password,
    });
    return expectStatus(response, 200).object['token']! as String;
  }

  /// Uploads a document and returns its ID once the server has processed it.
  Future<int> upload(
    String fileName,
    List<int> bytes, {
    Map<String, List<String>> fields = const {},
  }) async {
    final response = expectStatus(
      await _sendForm('documents/post_document/', fileName, bytes, fields),
      200,
    );
    return _waitForTask(response.json! as String);
  }

  Future<int> _waitForTask(String taskId) async {
    final deadline = DateTime.now().add(const Duration(minutes: 2));
    while (DateTime.now().isBefore(deadline)) {
      final response = await get('tasks/', {'task_id': taskId});
      final task = _firstTask(expectStatus(response, 200).json);
      final status = '${task?['status']}'.toLowerCase();
      if (status == 'success') return _documentId(task!);
      if (status == 'failure') throw StateError('Upload failed: $task');
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw TimeoutException('The server did not process the upload');
  }

  static Map<String, Object?>? _firstTask(Object? json) {
    final tasks = json is Map ? json['results'] : json;
    final list = tasks! as List<Object?>;
    return list.isEmpty ? null : list.first! as Map<String, Object?>;
  }

  static int _documentId(Map<String, Object?> task) {
    final ids = task['related_document_ids'];
    if (ids is List<Object?> && ids.isNotEmpty) return ids.first! as int;
    return int.parse('${task['related_document']}');
  }

  Future<ApiResponse> _sendForm(
    String path,
    String fileName,
    List<int> bytes,
    Map<String, List<String>> fields,
  ) {
    final boundary = 'satchel-${Random.secure().nextInt(1 << 32)}';
    final body = BytesBuilder();
    void write(String text) => body.add(utf8.encode(text));

    for (final MapEntry(:key, value: values) in fields.entries) {
      for (final value in values) {
        write(
          '--$boundary\r\n'
          'Content-Disposition: form-data; name="$key"\r\n\r\n$value\r\n',
        );
      }
    }
    write(
      '--$boundary\r\nContent-Disposition: form-data; name="document"; '
      'filename="$fileName"\r\n'
      'Content-Type: application/octet-stream\r\n\r\n',
    );
    body.add(bytes);
    write('\r\n--$boundary--\r\n');

    return _send(
      'POST',
      path,
      raw: body.takeBytes(),
      contentType: 'multipart/form-data; boundary=$boundary',
    );
  }

  Future<ApiResponse> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    List<int>? raw,
    String contentType = 'application/json',
  }) async {
    final client = directHttpClient();
    try {
      final uri = base.replace(path: '/api/$path', queryParameters: query);
      final request = await client.openUrl(method, uri);
      request.followRedirects = false;
      request.headers.set(
        'Accept',
        version == null
            ? 'application/json'
            : 'application/json; version=$version',
      );
      if (token case final token?) {
        request.headers.set('Authorization', 'Token $token');
      }
      final data = raw ?? (body == null ? null : utf8.encode(jsonEncode(body)));
      if (data != null) {
        request.headers.set('Content-Type', contentType);
        request.contentLength = data.length;
        request.add(data);
      }
      final response = await request.close();
      final bytes = BytesBuilder();
      await response.forEach(bytes.add);
      return ApiResponse(
        response.statusCode,
        response.headers,
        bytes.takeBytes(),
      );
    } finally {
      client.close();
    }
  }
}

/// Returns [response], or throws if its status is not [status].
ApiResponse expectStatus(ApiResponse response, int status) {
  if (response.status == status) return response;
  throw StateError(
    'Expected $status but got ${response.status}: ${response.text}',
  );
}
