import 'dart:convert';
import 'dart:io';

import 'paperless_api.dart';

/// Whether the server at [url] shows [name] on its login page. Sends no token.
Future<bool> serverShowsName(Uri url, String name) async {
  final client = directHttpClient();
  try {
    final request = await client.getUrl(url.replace(path: '/accounts/login/'));
    request.followRedirects = false;
    final response = await request.close();
    final page = await utf8.decodeStream(response);
    return response.statusCode == HttpStatus.ok && pageShowsName(page, name);
  } finally {
    client.close(force: true);
  }
}

/// Whether [name] is the whole text of an element in the HTML [page].
bool pageShowsName(String page, String name) =>
    RegExp('>\\s*${RegExp.escape(name)}\\s*<').hasMatch(page);
