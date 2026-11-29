import '../../tools/src/server_name.dart';
import '../../tools/src/test_server.dart';

/// A server that passed the checks, and the tokens for it.
typedef TestSettings = ({Uri url, String adminToken, String readerToken});

/// Returns the settings of the test run, or throws unless they belong to a
/// disposable server on this computer. Contract tests change data.
///
/// This protects against wrong settings, not against someone who gives a real
/// server the name of a test server.
Future<TestSettings> checkedSettings(
  Map<String, String> environment, {
  Future<bool> Function(Uri url, String name) showsName = serverShowsName,
}) async {
  String setting(String name) =>
      environment[name] ?? (throw StateError('$name is not set. $_advice'));

  final url = setting('SATCHEL_TEST_URL');
  final name = setting('SATCHEL_TEST_SERVER');
  final adminToken = setting('SATCHEL_TEST_ADMIN_TOKEN');
  final readerToken = setting('SATCHEL_TEST_READER_TOKEN');

  final address = _address(url);
  if (address == null) {
    throw StateError(
      'SATCHEL_TEST_URL must be http://127.0.0.1:<port>, on this computer. '
      '$_advice',
    );
  }
  if (!isTestServerName(name)) {
    throw StateError('SATCHEL_TEST_SERVER is not a test server. $_advice');
  }
  if (!await showsName(address, name)) {
    throw StateError(
      'The server at SATCHEL_TEST_URL does not show the name in '
      'SATCHEL_TEST_SERVER, so it was not started for these tests. $_advice',
    );
  }
  return (url: address, adminToken: adminToken, readerToken: readerToken);
}

const _advice = 'Run "dart tools/test_server.dart test".';

Uri? _address(String text) {
  // Compared as text, because an address that only looks local, such as one with
  // a user name, must not pass. Names are refused: they could lead elsewhere.
  final match = RegExp(r'^http://127\.0\.0\.1:([1-9][0-9]{0,4})$')
      .firstMatch(text);
  if (match == null || text.contains('\n')) return null;
  final port = int.parse(match[1]!);
  return port > 65535 ? null : Uri.parse(text);
}
