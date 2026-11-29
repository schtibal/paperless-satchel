// The checks shared by the pre-push hook and CI.
// Run from the repository root: dart tools/check.dart
import 'dart:io';

const _l10nOutput = 'lib/l10n/generated';

Future<void> main() async {
  final failed = await runChecks([
    Check('format', () {
      return _passes('dart', [
        'format',
        '--output=none',
        '--set-exit-if-changed',
        '.',
      ]);
    }),
    Check('localization', _l10nIsCurrent),
    Check('analyze', () => _passes('flutter', ['analyze', '--no-pub'])),
    Check('test', () => _passes('flutter', ['test', '--no-pub'])),
  ]);

  if (failed.isEmpty) return;
  stderr.writeln('Failed: ${failed.join(', ')}');
  exitCode = 1;
}

/// A named check. [run] returns whether it passed.
class Check {
  const Check(this.name, this.run);

  final String name;
  final Future<bool> Function() run;
}

/// Runs all [checks], even after a failure, and returns the failed names.
Future<List<String>> runChecks(List<Check> checks) async {
  final failed = <String>[];
  for (final check in checks) {
    stdout.writeln('== ${check.name}');
    try {
      if (!await check.run()) failed.add(check.name);
    } on Exception catch (error) {
      stderr.writeln(error);
      failed.add(check.name);
    }
  }
  return failed;
}

/// The paths in the output of `git status --porcelain`.
List<String> changedFiles(String porcelain) {
  return [
    for (final line in porcelain.split('\n'))
      if (line.trim().isNotEmpty) line.substring(3).trim(),
  ];
}

Future<bool> _l10nIsCurrent() async {
  if (!await _passes('flutter', ['gen-l10n'])) return false;
  if (!await _passes('dart', ['tools/pseudo_locale.dart'])) return false;

  final status = await Process.run('git', [
    'status',
    '--porcelain',
    '--',
    _l10nOutput,
  ]);
  if (status.exitCode != 0) {
    stderr.writeln(status.stderr);
    return false;
  }
  final changed = changedFiles(status.stdout as String);
  if (changed.isEmpty) return true;
  stderr.writeln('Commit the regenerated files: ${changed.join(', ')}');
  return false;
}

Future<bool> _passes(String executable, List<String> arguments) async {
  final process = await Process.start(
    executable,
    arguments,
    // On Windows, flutter and dart are batch files and need a shell.
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
  );
  return await process.exitCode == 0;
}
