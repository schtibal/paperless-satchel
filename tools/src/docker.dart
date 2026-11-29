import 'dart:convert';
import 'dart:io';

/// Finds a working Docker, on this computer or inside WSL. Returns null if
/// there is none.
Future<Docker?> findDocker({
  bool? isWindows,
  Future<bool> Function(List<String> command)? works,
}) async {
  final candidates = [
    const Docker(inWsl: false),
    if (isWindows ?? Platform.isWindows) const Docker(inWsl: true),
  ];
  for (final docker in candidates) {
    final check = docker.command(['compose', 'ls', '--quiet']);
    if (await (works ?? _works)(check)) return docker;
  }
  return null;
}

Future<bool> _works(List<String> command) async {
  try {
    final result = await Process.run(
      command.first,
      command.sublist(1),
      stdoutEncoding: null,
      stderrEncoding: null,
    ).timeout(const Duration(seconds: 60));
    return result.exitCode == 0;
  } on Exception {
    return false;
  }
}

/// How to run Docker commands.
class Docker {
  const Docker({required this.inWsl});

  final bool inWsl;

  /// The full command for Docker [arguments]. Inside WSL, the paths in them
  /// must be relative to [directory].
  List<String> command(List<String> arguments, {String? directory}) => [
    if (inWsl) ...[
      'wsl.exe',
      if (directory != null) ...['--cd', directory],
      '--exec',
    ],
    'docker',
    ...arguments,
  ];

  /// The environment that gives Docker these [variables].
  Map<String, String> environment(
    Map<String, String> variables, {
    Map<String, String>? existing,
  }) {
    if (!inWsl) return variables;
    final passedOn = (existing ?? Platform.environment)['WSLENV'] ?? '';
    return {
      ...variables,
      'WSLENV': [
        if (passedOn.isNotEmpty) passedOn,
        ...variables.keys,
      ].join(':'),
    };
  }

  /// Runs Docker, sends it [input] if there is any, and returns its output.
  /// Throws if it fails.
  Future<String> run(
    List<String> arguments, {
    required String directory,
    Map<String, String> variables = const {},
    String? input,
  }) async {
    final full = command(arguments, directory: directory);
    final process = await Process.start(
      full.first,
      full.sublist(1),
      workingDirectory: directory,
      environment: environment(variables),
    );
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    if (input != null) process.stdin.write(input);
    await process.stdin.close();
    final code = await process.exitCode;
    if (code == 0) return output;
    throw ProcessException(
      full.first,
      full.sublist(1),
      '${await output}\n${await errors}'.trim(),
      code,
    );
  }

  /// Keeps WSL running after this program ends, until [container] stops. Windows
  /// opens a terminal window for that, which shows [notice].
  Future<void> keepAwakeUntilStopped(String container, String notice) async {
    if (!inWsl) return;
    final full = waitCommand(container);
    await Process.start(
      full.first,
      full.sublist(1),
      environment: environment({'SATCHEL_NOTICE': notice}),
      mode: ProcessStartMode.detached,
    );
  }

  /// The notice is in the environment, because quoting it for Windows, WSL and a
  /// shell would be fragile.
  List<String> waitCommand(String container) => [
    ...['wsl.exe', '--exec', 'sh', '-c'],
    'printenv SATCHEL_NOTICE; exec docker wait $container',
  ];

  /// Keeps WSL running. It stops within seconds of the last program on Windows
  /// that uses it, even with containers running. Returns what ends that.
  Future<void Function()> keepAwake() async {
    if (!inWsl) return () {};
    // "cat" ends when this program does, however that happens, because its
    // input closes.
    final process = await Process.start('wsl.exe', ['--exec', 'cat']);
    return process.kill;
  }
}
