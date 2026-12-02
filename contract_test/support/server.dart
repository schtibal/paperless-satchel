import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/paperless_api.dart';
import 'guard.dart';

/// The address of the server that the test run started. Like the clients, only
/// available after [checkServer].
late final Uri serverUrl;

/// Sees only the data in the export, which other tests do not change. Use it to
/// read.
late final PaperlessApi readerApi;

/// Use it to write, and only to what the test itself creates. Leave the admin as
/// the owner, so that the reader does not see it.
late final PaperlessApi adminApi;

/// For tests that upload. The server processes one document at a time, and in CI
/// takes up to 10 seconds for each. Longer than one upload waits for the server,
/// so that its own error is seen.
const uploadTimeout = Timeout(Duration(minutes: 3));

/// The certificates made for this test run.
final certificates = Directory(
  Platform.environment['SATCHEL_TEST_CERTIFICATES'] ??
      (throw StateError('SATCHEL_TEST_CERTIFICATES is not set.')),
);

/// Throws unless the server was started for this test run.
Future<void> checkServer() async {
  final settings = await checkedSettings(Platform.environment);
  serverUrl = settings.url;
  readerApi = PaperlessApi(settings.url, token: settings.readerToken);
  adminApi = PaperlessApi(settings.url, token: settings.adminToken);
}
