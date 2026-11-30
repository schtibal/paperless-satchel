import 'package:http/http.dart' as http;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';

const _path = 'token/';

/// Anything else does not fit in a header.
final _validToken = RegExp(r'^[\x21-\x7e]+$');

/// What a server offers without a login.
class ServerApi {
  ServerApi({required Uri serverUrl, required http.Client httpClient})
    : _client = ApiClient(serverUrl: serverUrl, httpClient: httpClient);

  final ApiClient _client;

  /// Throws unless the address looks like that of a paperless-ngx server that
  /// the app can use. Other software may look the same.
  Future<void> check({Future<void>? cancel}) async {
    final response = await _client.send('GET', _path, cancel: cancel);
    if (response.status >= 500) throw const ServerErrorException();
    if (!response.isJson) throw const NotPaperlessException();
    if (response.status == 406) throw const UnsupportedVersionException();
    // It is only for logins, so a GET is not allowed.
    final allowed = response.headers['allow'] ?? '';
    if (response.status != 405 || !allowed.contains('POST')) {
      throw const NotPaperlessException();
    }
  }

  /// Returns a token for this user. Neither the username nor the password is
  /// kept.
  Future<String> logIn({
    required String username,
    required String password,
    Future<void>? cancel,
  }) async {
    final response = await _client.send(
      'POST',
      _path,
      body: {'username': username, 'password': password},
      cancel: cancel,
    );
    if (response.status == 400 && response.isJson) {
      throw const WrongLoginException();
    }
    final token = _client.success(response).object['token'];
    if (token is String && _validToken.hasMatch(token)) return token;
    throw const UnexpectedAnswerException();
  }
}
