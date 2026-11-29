import 'package:flutter_test/flutter_test.dart';

import '../../tools/check.dart';

void main() {
  group('runChecks', () {
    test(
      'runs every check and returns the names of those that failed',
      () async {
        final ran = <String>[];
        Check check(String name, {required bool passes}) =>
            Check(name, () async {
              ran.add(name);
              return passes;
            });

        final failed = await runChecks([
          check('one', passes: false),
          check('two', passes: true),
          check('three', passes: false),
        ]);

        expect(ran, ['one', 'two', 'three']);
        expect(failed, ['one', 'three']);
      },
    );

    test('counts a check that throws as failed', () async {
      final failed = await runChecks([
        Check('broken', () async => throw const FormatException('no')),
      ]);

      expect(failed, ['broken']);
    });
  });

  group('changedFiles', () {
    test('is empty when git reports nothing', () {
      expect(changedFiles('\n'), isEmpty);
    });

    test('lists modified and new files', () {
      expect(changedFiles(' M lib/a.dart\r\n?? lib/b.dart\n'), [
        'lib/a.dart',
        'lib/b.dart',
      ]);
    });
  });
}
