import 'package:flutter/foundation.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What an empty login form starts with.
class LoginPrefill {
  const LoginPrefill({
    this.serverAddress = '',
    this.username = '',
    this.password = '',
  });

  final String serverAddress;
  final String username;
  final String password;

  @override
  String toString() => 'LoginPrefill(hidden)';
}

const _server = String.fromEnvironment('SATCHEL_DEV_SERVER');
const _username = String.fromEnvironment('SATCHEL_DEV_USERNAME');

/// Empty in release builds, and without the settings of a developer.
final loginPrefillProvider = Provider((ref) {
  // Inside a constant condition, so that the compiler leaves the settings out of
  // release builds. tools/release_check.dart checks that.
  if (!kReleaseMode) {
    return devPrefill(server: _server, username: _username);
  }
  return const LoginPrefill();
});

/// What the settings of a developer fill in.
///
/// A password only for the dev server of tools/dev_server.dart. It is public.
LoginPrefill devPrefill({required String server, required String username}) =>
    LoginPrefill(
      serverAddress: server,
      username: username,
      password: _devServers.contains(server) && _devUsers.contains(username)
          ? 'satchel-test'
          : '',
    );

const _devUsers = {'admin', 'reader'};

/// Compared as a whole, so that no other address is taken for one of these.
const _devServers = {
  'http://127.0.0.1:8010',
  'http://127.0.0.1:8010/',
  'http://localhost:8010',
  'http://localhost:8010/',
  'http://10.0.2.2:8010',
  'http://10.0.2.2:8010/',
};
