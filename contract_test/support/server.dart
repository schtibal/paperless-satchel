import 'dart:io';

import '../../tools/src/paperless_api.dart';

/// The address of the server that the test run started.
final Uri serverUrl = Uri.parse(_setting('SATCHEL_TEST_URL'));

/// Sees only the data in the export, which other tests do not change. Use it to
/// read.
final PaperlessApi readerApi = PaperlessApi(
  serverUrl,
  token: _setting('SATCHEL_TEST_READER_TOKEN'),
);

/// Use it to write, and only to what the test itself creates. Leave the admin as
/// the owner, so that the reader does not see it.
final PaperlessApi adminApi = PaperlessApi(
  serverUrl,
  token: _setting('SATCHEL_TEST_ADMIN_TOKEN'),
);

String _setting(String name) {
  final value = Platform.environment[name];
  if (value != null) return value;
  throw StateError('$name is not set. Run "dart tools/test_server.dart test".');
}
