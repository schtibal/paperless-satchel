import 'package:flutter_test/flutter_test.dart';

import '../../tools/setup.dart';

void main() {
  group('versionProblem', () {
    test('accepts the pinned version, ignoring surrounding whitespace', () {
      expect(versionProblem(pinned: '3.47.7\r\n', actual: '3.47.7'), isNull);
    });

    test('reports both versions when they differ', () {
      final problem = versionProblem(pinned: '3.47.7\n', actual: '3.50.0');

      expect(problem, allOf(contains('3.47.7'), contains('3.50.0')));
    });
  });

  test('frameworkVersion reads the machine-readable version output', () {
    expect(frameworkVersion('{"frameworkVersion": "3.47.7"}'), '3.47.7');
  });
}
