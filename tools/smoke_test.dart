// Runs the smoke test on an iOS simulator, for CI.
// Usage: dart tools/smoke_test.dart <simulator-id>
//
// Launching on a CI simulator sometimes hangs. A hang is retried once on a
// restarted simulator. A test that fails is never retried.
import 'dart:io';

const _limit = Duration(minutes: 8);

Future<void> main(List<String> arguments) async {
  final device = arguments.single;
  exitCode = await runAttempts(
    attempt: () => runLimited('flutter', [
      'test',
      '--no-pub',
      '--verbose',
      'integration_test/smoke_test.dart',
      '-d',
      device,
    ], limit: _limit),
    reset: () => _restartSimulator(device),
    maxAttempts: 2,
  );
}

/// Calls [attempt] until it returns an exit code, at most [maxAttempts] times.
///
/// A null result means that the attempt timed out. [reset] runs before each
/// retry.
Future<int> runAttempts({
  required Future<int?> Function() attempt,
  required Future<void> Function() reset,
  required int maxAttempts,
}) async {
  for (var number = 1; number <= maxAttempts; number++) {
    final code = await attempt();
    if (code != null) return code;
    stdout.writeln('::warning::Smoke test attempt $number timed out.');
    if (number < maxAttempts) await reset();
  }
  return 1;
}

/// Runs a process and returns its exit code, or null if it passes [limit].
Future<int?> runLimited(
  String executable,
  List<String> arguments, {
  required Duration limit,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    mode: ProcessStartMode.inheritStdio,
  );
  final exit = process.exitCode.then<int?>((code) => code);
  final code = await exit.timeout(limit, onTimeout: () => null);
  if (code != null) return code;

  process.kill();
  final stopped = await exit.timeout(
    const Duration(seconds: 10),
    onTimeout: () => null,
  );
  if (stopped == null) process.kill(ProcessSignal.sigkill);
  return null;
}

Future<void> _restartSimulator(String device) async {
  const limit = Duration(minutes: 4);
  for (final command in [
    ['shutdown', device],
    ['erase', device],
    ['boot', device],
    ['bootstatus', device],
  ]) {
    await runLimited('xcrun', ['simctl', ...command], limit: limit);
  }
}
