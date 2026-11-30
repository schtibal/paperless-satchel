import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/tool_docs.dart';

void main() {
  group('toolDocProblems', () {
    List<String> problems(String docs) => toolDocProblems(
      docs: docs,
      tools: {'tools/a.dart'},
      settings: {'SATCHEL_URL'},
    );

    test('accepts a complete reference', () {
      expect(problems('## `tools/a.dart`\n\nReads `SATCHEL_URL`.'), isEmpty);
    });

    test('finds a missing tool, even when the text mentions it', () {
      expect(problems('See `tools/a.dart` and SATCHEL_URL.'), [
        'No entry for tools/a.dart',
      ]);
    });

    test('finds an entry for a tool that does not exist', () {
      expect(problems('## `tools/a.dart`\n## `tools/b.dart`\nSATCHEL_URL'), [
        'tools/b.dart does not exist',
      ]);
    });

    test('finds a missing setting', () {
      expect(problems('## `tools/a.dart`\nSATCHEL_URL_OLD'), [
        'No mention of SATCHEL_URL',
        'SATCHEL_URL_OLD is not used',
      ]);
    });
  });

  test('docs/tools.md describes every tool and setting', () {
    final tools = {
      ..._files('tools', recursive: false, (path) => path.endsWith('.dart')),
      ..._files('tools', (path) => path.endsWith('.yaml')),
      ..._files('hooks', (_) => true),
    };
    // Without this, the check would pass if no files were found.
    expect(
      tools,
      containsAll([
        'tools/check.dart',
        'tools/paperless/compose.yaml',
        'hooks/pre-push',
      ]),
    );

    final sources = {
      ...tools,
      for (final root in ['lib', 'tools/src', 'contract_test'])
        ..._files(root, (path) => path.endsWith('.dart')),
      ..._files('.github/workflows', (path) => path.endsWith('.yml')),
      'android/app/build.gradle.kts',
      'windows/CMakeLists.txt',
    };
    expect(
      toolDocProblems(
        docs: File('docs/tools.md').readAsStringSync(),
        tools: tools,
        settings: {
          for (final path in sources)
            ...settingsIn(File(path).readAsStringSync()),
        },
      ),
      isEmpty,
    );
  });
}

/// The matching files in [root], by path with forward slashes.
Set<String> _files(
  String root,
  bool Function(String path) matches, {
  bool recursive = true,
}) => {
  for (final file in Directory(
    root,
  ).listSync(recursive: recursive).whereType<File>())
    if (p.posix.joinAll(p.split(file.path)) case final path when matches(path))
      path,
};
