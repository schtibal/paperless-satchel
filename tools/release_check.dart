// Checks that compiled release builds contain no settings for development.
// Build with the settings below, then run from the repository root:
// dart tools/release_check.dart <libapp.so or app.so>...
import 'dart:convert';
import 'dart:io';

/// What the release must be built with as SATCHEL_DEV_SERVER.
const markedServer = 'https://left-out.example.com';

/// What the release must be built with as SATCHEL_DEV_USERNAME.
const markedUsername = 'left-out-user';

/// The password of the dev server.
const devPassword = 'satchel-test';

/// Text that every build contains, which shows that text can be found.
const proof = 'Server address';

void main(List<String> paths) {
  if (paths.isEmpty) {
    stderr.writeln('Usage: dart tools/release_check.dart <file>...');
    exitCode = 64;
    return;
  }
  for (final path in paths) {
    final problems = releaseProblems(File(path).readAsBytesSync());
    for (final problem in problems) {
      stderr.writeln('$path $problem');
      exitCode = 1;
    }
    if (problems.isEmpty) stdout.writeln('$path is fine');
  }
}

/// What is wrong with the compiled app in [bytes].
List<String> releaseProblems(List<int> bytes) {
  final text = latin1.decode(bytes);
  // Dart keeps text in one or two bytes per character.
  bool has(String value) =>
      text.contains(value) ||
      text.contains(value.split('').map((c) => '$c\u0000').join());
  return [
    if (!has(proof))
      'does not contain "$proof", so this is not the compiled app',
    for (final value in [markedServer, markedUsername, devPassword])
      if (has(value)) 'contains "$value"',
  ];
}
