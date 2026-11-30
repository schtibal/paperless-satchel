import 'package:flutter_test/flutter_test.dart';

import '../../tools/doctor.dart';

void main() {
  group('examine', () {
    test('finds no problem when everything is in place', () async {
      final report = await examine([
        Requirement('Basics', 'Flutter', () async => null),
      ]);

      expect(report.healthy, isTrue);
      expect(report.lines, ['Basics', '  ok       Flutter']);
    });

    test('says how to fix each problem', () async {
      final report = await examine([
        Requirement('Basics', 'Flutter', () async => 'Install it.'),
        Requirement('Basics', 'Hook', () async => null),
        Requirement('Server', 'Docker', () async => 'Start it.'),
      ]);

      expect(report.healthy, isFalse);
      expect(report.lines, [
        'Basics',
        '  problem  Flutter: Install it.',
        '  ok       Hook',
        'Server',
        '  problem  Docker: Start it.',
      ]);
    });

    test('carries on when a check cannot run', () async {
      final report = await examine([
        Requirement(
          'Basics',
          'Flutter',
          () async => throw const FormatException('odd'),
        ),
        Requirement('Basics', 'Hook', () async => null),
      ]);

      expect(report.healthy, isFalse);
      expect(report.lines, hasLength(3));
    });
  });

  group('flutterProblem', () {
    test('accepts the pinned version', () {
      expect(flutterProblem('{"frameworkVersion":"3.50.1"}', '3.50.1'), isNull);
    });

    test('names both versions when they differ', () {
      expect(
        flutterProblem('{"frameworkVersion":"3.47.7"}', '3.50.1'),
        allOf(contains('3.47.7'), contains('3.50.1')),
      );
    });

    test('ignores text before the JSON', () {
      expect(
        flutterProblem('Welcome!\n{"frameworkVersion":"3.50.1"}', '3.50.1'),
        isNull,
      );
    });

    test('explains a missing Flutter', () {
      expect(flutterProblem(null, '3.50.1'), contains('3.50.1'));
    });
  });

  group('generatedProblem', () {
    const sources = {'lib/a/b.dart': "part 'b.g.dart';"};

    test('accepts code that has been generated', () {
      expect(
        generatedProblem(sources, {'lib/a/b.dart', 'lib/a/b.g.dart'}),
        isNull,
      );
    });

    test('finds code that has not', () {
      expect(
        generatedProblem(sources, {'lib/a/b.dart', 'lib/b.g.dart'}),
        contains('build_runner'),
      );
    });
  });

  group('atlProblem', () {
    test('accepts an installation', () {
      expect(atlProblem('installation\n'), isNull);
    });

    test('explains a missing one', () {
      expect(atlProblem('\n'), contains('ATL'));
      expect(atlProblem(null), contains('ATL'));
    });
  });

  group('compilerProblem', () {
    test('accepts an installation', () {
      expect(compilerProblem('installation\n'), isNull);
    });

    test('explains a missing one', () {
      expect(compilerProblem('\n'), contains('C compiler'));
      expect(compilerProblem(null), contains('C compiler'));
    });
  });

  group('developerModeProblem', () {
    const name = '    AllowDevelopmentWithoutDevLicense    REG_DWORD    ';

    test('accepts that it is on', () {
      expect(developerModeProblem('HKEY\r\n${name}0x1\r\n'), isNull);
    });

    test('explains that it is off', () {
      for (final output in ['${name}0x0\r\n', '', null]) {
        expect(
          developerModeProblem(output),
          contains('Developer Mode'),
          reason: '$output',
        );
      }
    });
  });

  group('composeProblem', () {
    test('accepts recent versions', () {
      for (final version in ['2.17.0', 'v2.40.1', '5.8.1\n']) {
        expect(composeProblem(version), isNull, reason: version);
      }
    });

    test('rejects old or unreadable versions', () {
      for (final version in ['1.29.2', '2.16.0', 'unknown']) {
        expect(composeProblem(version), isNotNull, reason: version);
      }
    });
  });
}
