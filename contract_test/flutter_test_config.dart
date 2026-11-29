import 'dart:async';

import 'support/server.dart';

/// Runs before every test file in this folder, so that none can forget it.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await checkServer();
  await testMain();
}
