// Checks what this computer needs to work on the app. Changes nothing.
// Run from the repository root: dart tools/doctor.dart
import 'dart:io';

import 'setup.dart';
import 'src/docker.dart';

Future<void> main() async {
  final report = await examine([
    const Requirement('Code and tests', 'Flutter version', _flutter),
    const Requirement('Code and tests', 'Packages', _packages),
    const Requirement('Code and tests', 'Generated code', _generated),
    const Requirement('Code and tests', 'Pre-push hook', _hook),
    const Requirement('Code and tests', 'C compiler', _compiler),
    if (Platform.isWindows)
      const Requirement('Code and tests', 'Developer Mode', _developerMode),
    const Requirement('Test and dev servers', 'Docker with Compose', _docker),
    const Requirement('Android', 'Android SDK', _android),
    if (Platform.isMacOS) const Requirement('iOS', 'Xcode', _xcode),
    if (Platform.isWindows)
      const Requirement('Windows', 'Visual Studio with C++ ATL', _atl),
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

/// [paths] are the files in lib/. [sources] says what each declares.
String? generatedProblem(Map<String, String> sources, Set<String> paths) {
  final part = RegExp(r"^part '([^']+\.g\.dart)';", multiLine: true);
  for (final MapEntry(key: path, value: source) in sources.entries) {
    for (final match in part.allMatches(source)) {
      final folder = path.substring(0, path.lastIndexOf('/') + 1);
      if (!paths.contains('$folder${match[1]}')) {
        return 'Run "dart run build_runner build".';
      }
    }
  }
  return null;
}

/// [output] is what vswhere printed for installations with ATL, or null.
String? atlProblem(String? output) {
  if (output != null && output.trim().isNotEmpty) return null;
  return 'Add "C++ ATL" in the Visual Studio Installer.';
}

/// [output] is what a C compiler says of itself, or where one is installed.
String? compilerProblem(String? output) {
  if (output != null && output.trim().isNotEmpty) return null;
  return Platform.isWindows
      ? 'Found no C compiler. Add "Desktop development with C++" in the Visual '
            'Studio Installer.'
      : 'Found no C compiler. Install clang or gcc, or on a Mac Xcode.';
}

/// [output] is what `reg query` printed, or null.
String? developerModeProblem(String? output) {
  if (output != null && RegExp(r'REG_DWORD\s+0x1\b').hasMatch(output)) {
    return null;
  }
  return 'Turn on Developer Mode in the settings of Windows.';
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

Future<String?> _generated() async {
  final files = [
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>())
      file.path.replaceAll(r'\', '/'),
  ];
  return generatedProblem({
    for (final path in files)
      if (path.endsWith('.dart') && !path.endsWith('.g.dart'))
        path: File(path).readAsStringSync(),
  }, files.toSet());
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

Future<String?> _atl() async => atlProblem(
  await _visualStudioWith('Microsoft.VisualStudio.Component.VC.ATL'),
);

Future<String?> _compiler() async {
  if (Platform.isWindows) {
    return compilerProblem(
      await _visualStudioWith(
        'Microsoft.VisualStudio.Component.VC.Tools.x86.x64',
      ),
    );
  }
  return compilerProblem(
    await _output('clang', ['--version']) ??
        await _output('gcc', ['--version']),
  );
}

Future<String?> _developerMode() async => developerModeProblem(
  await _output('reg', [
    'query',
    r'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock',
    '/v',
    'AllowDevelopmentWithoutDevLicense',
  ], shell: false),
);

/// Where Visual Studio with a component is installed.
Future<String?> _visualStudioWith(String component) {
  final programs = Platform.environment['ProgramFiles(x86)'];
  return _output('$programs/Microsoft Visual Studio/Installer/vswhere.exe', [
    '-products',
    '*',
    '-requires',
    component,
    '-property',
    'installationPath',
  ], shell: false);
}

Future<String?> _output(
  String executable,
  List<String> arguments, {
  bool shell = true,
}) async {
  try {
    final result = await Process.run(
      executable,
      arguments,
      // On Windows, flutter is a batch file and needs a shell.
      runInShell: shell && Platform.isWindows,
    );
    return result.exitCode == 0 ? result.stdout as String : null;
  } on ProcessException {
    return null;
  }
}
