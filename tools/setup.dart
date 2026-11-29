// Prepares a fresh clone. Run from the repository root: dart tools/setup.dart
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final pinFile = File('.github/flutter-version.txt');
  if (!pinFile.existsSync()) {
    _fail('Run this from the repository root.');
  }

  final version = await _flutter(['--version', '--machine'], capture: true);
  final problem = versionProblem(
    pinned: pinFile.readAsStringSync(),
    actual: frameworkVersion(version),
  );
  if (problem != null) {
    _fail(problem);
  }

  await _flutter(['pub', 'get', '--enforce-lockfile']);
  await _flutter(['gen-l10n']);
  await _run('dart', ['run', 'build_runner', 'build']);
  await _enableHooks();
  stdout.writeln('Setup complete.');
}

/// Returns a message when [actual] is not the [pinned] version, or null.
String? versionProblem({required String pinned, required String actual}) {
  final expected = pinned.trim();
  if (expected == actual) return null;
  return 'This project needs Flutter $expected, but found $actual.';
}

/// Reads the version from the output of `flutter --version --machine`.
String frameworkVersion(String machineOutput) {
  final json = jsonDecode(machineOutput) as Map<String, dynamic>;
  return json['frameworkVersion'] as String;
}

Future<String> _flutter(List<String> arguments, {bool capture = false}) =>
    _run('flutter', arguments, capture: capture);

Future<String> _run(
  String executable,
  List<String> arguments, {
  bool capture = false,
}) async {
  final process = await Process.start(
    executable,
    arguments,
    // On Windows, flutter and dart are batch files and need a shell.
    runInShell: Platform.isWindows,
    mode: capture ? ProcessStartMode.normal : ProcessStartMode.inheritStdio,
  );
  var output = '';
  if (capture) {
    final errors = stderr.addStream(process.stderr);
    output = await utf8.decodeStream(process.stdout);
    await errors;
  }
  if (await process.exitCode != 0) {
    _fail('$executable ${arguments.join(' ')} failed.');
  }
  return output;
}

Future<void> _enableHooks() async {
  final result = await Process.run('git', [
    'config',
    'core.hooksPath',
    'hooks',
  ]);
  if (result.exitCode != 0) {
    _fail('Could not enable the git hooks: ${result.stderr}');
  }
}

Never _fail(String message) {
  stderr.writeln(message);
  exit(1);
}
