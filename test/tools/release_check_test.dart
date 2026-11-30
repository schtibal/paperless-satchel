import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../tools/release_check.dart';
import '../../tools/src/paperless_server.dart';

void main() {
  List<int> app(String text) => [0, 255, ...latin1.encode(text), 0, 200];

  test('accepts an app without the settings', () {
    expect(releaseProblems(app(proof)), isEmpty);
  });

  test('finds the settings and the password of the dev server', () {
    for (final text in [markedServer, markedUsername, devPassword]) {
      expect(releaseProblems(app('$proof...$text...')), ['contains "$text"']);
      expect(releaseProblems(app('$text$proof')), ['contains "$text"']);
    }
  });

  test('finds text of two bytes per character', () {
    final wide = [
      for (final unit in markedServer.codeUnits) ...[unit, 0],
    ];
    expect(releaseProblems([...app(proof), ...wide]), [
      'contains "$markedServer"',
    ]);
  });

  test('refuses a file in which it could not find anything', () {
    expect(releaseProblems(app('compressed')), [
      'does not contain "$proof", so this is not the compiled app',
    ]);
    expect(releaseProblems([]), hasLength(1));
  });

  test('searches for the password that the dev server has', () {
    expect(devPassword, admin.password);
    expect(devPassword, reader.password);
  });

  group('the command', () {
    late Directory folder;

    setUp(() => folder = Directory.systemTemp.createTempSync('release_check'));
    tearDown(() => folder.deleteSync(recursive: true));

    Future<int> run(List<String> contents) async {
      final paths = [
        for (final (index, text) in contents.indexed)
          (File(
            p.join(folder.path, '$index'),
          )..writeAsBytesSync(app(text))).path,
      ];
      final result = await Process.run('dart', [
        p.join('tools', 'release_check.dart'),
        ...paths,
      ], runInShell: true);
      return result.exitCode;
    }

    test('succeeds when every file is fine', () async {
      expect(await run([proof, proof]), 0);
    });

    test('fails when one file is not', () async {
      expect(await run([proof, '$proof $markedServer']), 1);
    });

    test('fails without files', () async {
      expect(await run([]), 64);
    });
  });
}
