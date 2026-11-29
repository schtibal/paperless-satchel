import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'support/network_guard.dart';

/// Runs before every test file in this folder.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Installed for each test, because flutter_test sets its own HTTP client
  // when its binding starts.
  setUp(() => addTearDown(installNetworkGuard()));

  await testMain();
}
