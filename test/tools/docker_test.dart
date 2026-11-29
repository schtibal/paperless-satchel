import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/docker.dart';

void main() {
  Future<bool> Function(List<String>) answers(List<String> working) =>
      (command) async => working.contains(command.first);

  group('findDocker', () {
    test('prefers Docker on the host', () async {
      final docker = await findDocker(
        isWindows: true,
        works: answers(['docker', 'wsl.exe']),
      );

      expect(docker!.inWsl, isFalse);
    });

    test('uses Docker inside WSL on Windows', () async {
      final docker = await findDocker(
        isWindows: true,
        works: answers(['wsl.exe']),
      );

      expect(docker!.inWsl, isTrue);
    });

    test('does not look for WSL elsewhere', () async {
      final docker = await findDocker(
        isWindows: false,
        works: answers(['wsl.exe']),
      );

      expect(docker, isNull);
    });
  });

  group('Docker.command', () {
    test('runs docker directly on the host', () {
      expect(const Docker(inWsl: false).command(['compose', 'ls']), [
        'docker',
        'compose',
        'ls',
      ]);
    });

    test('runs docker in the same directory inside WSL', () {
      expect(
        const Docker(inWsl: true).command(['ps'], directory: r'D:\work here'),
        ['wsl.exe', '--cd', r'D:\work here', '--exec', 'docker', 'ps'],
      );
    });
  });

  test('the window in WSL shows the notice, then waits for the container', () {
    expect(const Docker(inWsl: true).waitCommand('a-b-1'), [
      'wsl.exe',
      '--exec',
      'sh',
      '-c',
      'printenv SATCHEL_NOTICE; exec docker wait a-b-1',
    ]);
  });

  group('Docker.environment', () {
    const variables = {'SATCHEL_PORT': '1', 'SATCHEL_SECRET_KEY': '2'};

    test('is unchanged on the host', () {
      expect(
        const Docker(inWsl: false).environment(variables, existing: const {}),
        variables,
      );
    });

    test('is passed on to WSL, keeping what is passed on already', () {
      expect(
        const Docker(inWsl: true)
            .environment(variables, existing: {'WSLENV': 'FOO/p'}),
        {...variables, 'WSLENV': 'FOO/p:SATCHEL_PORT:SATCHEL_SECRET_KEY'},
      );
    });
  });
}
