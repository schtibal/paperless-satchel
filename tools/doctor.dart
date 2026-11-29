// Checks what this computer needs to work on the app. Changes nothing.
// Run from the repository root: dart tools/doctor.dart
import 'dart:io';

import 'setup.dart';
import 'src/docker.dart';

Future<void> main() async {
  final report = await examine([
    const Requirement('Code and tests', 'Flutter version', _flutter),
    const Requirement('Code and tests', 'Packages', _packages),
    const Requirement('Code and tests', 'Pre-push hook', _hook),
    const Requirement('Contract tests', 'Docker with Compose', _docker),
    const Requirement('Android', 'Android SDK', _android),
    if (Platform.isMacOS) const Requirement('iOS', 'Xcode', _xcode),
  ]);
  report.lines.forEach(stdout.writeln);
  if (!report.healthy) exitCode = 1;
}

/// Something needed for one [level] of work.
class Requirement {
  const Requirement(this.level, this.name, this.findProblem);

  final String level;
  final String name;

  /// Returns what is wrong and how to fix it, or null.
  final Future<String?> Function() findProblem;
}

typedef Report = ({List<String> lines, bool healthy});

/// Checks every requirement, even after a problem.
Future<Report> examine(List<Requirement> requirements) async {
  final lines = <String>[];
  var healthy = true;
  String? level;
  for (final requirement in requirements) {
    if (requirement.level != level) {
      level = requirement.level;
      lines.add(level);
    }
    String? problem;
    try {
      problem = await requirement.findProblem();
    } on Exception catch (error) {
      problem = 'Could not check: $error';
    }
    if (problem != null) healthy = false;
    lines.add(
      problem == null
          ? '  ok       ${requirement.name}'
          : '  problem  ${requirement.name}: $problem',
    );
  }
  return (lines: lines, healthy: healthy);
}

/// [output] is what `flutter --version --machine` printed, or null if it
/// failed.
String? flutterProblem(String? output, String pinned) {
  if (output == null) return 'Install Flutter $pinned and add it to your PATH.';
  return versionProblem(
    pinned: pinned,
    actual: frameworkVersion(output.substring(output.indexOf('{'))),
  );
}

/// [output] is what `docker compose version --short` printed.
String? composeProblem(String output) {
  final version = RegExp(r'^v?(\d+)\.(\d+)').firstMatch(output.trim());
  if (version != null) {
    final major = int.parse(version[1]!);
    final minor = int.parse(version[2]!);
    if (major > 2 || (major == 2 && minor >= 17)) return null;
  }
  return 'Found "${output.trim()}". Install Compose 2.17 or later.';
}

Future<String?> _flutter() async {
  final pinned = File('.github/flutter-version.txt').readAsStringSync().trim();
  return flutterProblem(
    await _output('flutter', ['--version', '--machine']),
    pinned,
  );
}

Future<String?> _packages() async {
  if (File('.dart_tool/package_config.json').existsSync()) return null;
  return 'Run "dart tools/setup.dart".';
}

Future<String?> _hook() async {
  final path = await _output('git', ['config', 'core.hooksPath']);
  if (path?.trim() == 'hooks') return null;
  return 'Run "dart tools/setup.dart".';
}

Future<String?> _docker() async {
  final docker = await findDocker();
  if (docker == null) {
    return Platform.isWindows
        ? 'Install Docker, or Docker Engine inside your default WSL '
              'distribution, and let your user run it without sudo.'
        : 'Install Docker Engine with Compose, start it, and let your user '
              'run it without sudo.';
  }
  final version = await docker.run([
    'compose',
    'version',
    '--short',
  ], directory: Directory.current.path);
  return composeProblem(version);
}

Future<String?> _android() async {
  final environment = Platform.environment;
  final locations = [
    environment['ANDROID_HOME'],
    environment['ANDROID_SDK_ROOT'],
    if (environment['LOCALAPPDATA'] case final data?) '$data/Android/Sdk',
    if (environment['HOME'] case final home?) ...[
      '$home/Android/Sdk',
      '$home/Library/Android/sdk',
    ],
  ];
  final found = locations.nonNulls.any(
    (path) => Directory('$path/platform-tools').existsSync(),
  );
  return found ? null : 'Install Android Studio, then run "flutter doctor".';
}

Future<String?> _xcode() async {
  final found = await _output('xcodebuild', ['-version']);
  return found == null ? 'Install Xcode, then run "flutter doctor".' : null;
}

Future<String?> _output(String executable, List<String> arguments) async {
  try {
    final result = await Process.run(
      executable,
      arguments,
      // On Windows, flutter is a batch file and needs a shell.
      runInShell: Platform.isWindows,
    );
    return result.exitCode == 0 ? result.stdout as String : null;
  } on ProcessException {
    return null;
  }
}
