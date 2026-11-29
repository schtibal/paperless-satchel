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

  /// Runs Docker and returns its output. Throws if it fails.
  Future<String> run(
    List<String> arguments, {
    required String directory,
    Map<String, String> variables = const {},
  }) async {
    final full = command(arguments, directory: directory);
    final result = await Process.run(
      full.first,
      full.sublist(1),
      workingDirectory: directory,
      environment: environment(variables),
      stdoutEncoding: utf8,
      stderrEncoding: utf8,
    );
    if (result.exitCode == 0) return result.stdout as String;
    throw ProcessException(
      full.first,
      full.sublist(1),
      '${result.stdout}\n${result.stderr}'.trim(),
      result.exitCode,
    );
  }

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
