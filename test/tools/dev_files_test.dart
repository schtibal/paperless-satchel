import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/tool_docs.dart';

void main() {
  const settings = {'SATCHEL_DEV_SERVER', 'SATCHEL_DEV_USERNAME'};

  String read(String name) => File(p.join('dev', name)).readAsStringSync();

  test('git ignores the settings of a contributor, and no example', () async {
    Future<int> ignored(String path) async =>
        (await Process.run('git', ['check-ignore', '--quiet', path])).exitCode;
    expect(await ignored('dev/local.json'), 0);
    expect(await ignored('dev/my-server.json'), 0);
    expect(await ignored('.vscode/launch.json'), 0);
    expect(await ignored('dev/example.json'), 1);
    expect(await ignored('dev/launch.example.json'), 1);
  });

  test('the example has every setting, and a made-up server', () {
    final example = jsonDecode(read('example.json')) as Map<String, dynamic>;
    expect(example.keys.toSet(), settings);
    expect(
      Uri.parse(example['SATCHEL_DEV_SERVER'] as String).host,
      endsWith('.example.com'),
    );
  });

  test('the app reads these settings, and none for a token or password', () {
    final read = {
      for (final file in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart')) ...settingsIn(file.readAsStringSync()),
    };
    expect(read, containsAll(settings));
    expect(
      read.where((name) => RegExp('TOKEN|PASSWORD').hasMatch(name)),
      isEmpty,
    );
  });

  test('there is a launch profile for each server', () {
    final launch =
        jsonDecode(read('launch.example.json')) as Map<String, dynamic>;
    final profiles = [
      for (final profile in launch['configurations'] as List<dynamic>)
        (profile as Map<String, dynamic>)['toolArgs'] as List<dynamic>,
    ];
    Matcher server(String address) =>
        contains('--dart-define=SATCHEL_DEV_SERVER=$address');
    expect(profiles, [
      server('http://10.0.2.2:8010'),
      server('http://127.0.0.1:8010'),
      ['--dart-define-from-file=dev/local.json'],
    ]);
    for (final name in settingsIn(read('launch.example.json'))) {
      expect(settings, contains(name));
    }
  });
}
