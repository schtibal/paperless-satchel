import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/smoke_test.dart';

void main() {
  group('runAttempts', () {
    late int resets;

    Future<int> run(List<int?> results) {
      resets = 0;
      var next = 0;
      return runAttempts(
        attempt: () async => results[next++],
        reset: () async => resets++,
        maxAttempts: 2,
      );
    }

    test('passes at once', () async {
      expect(await run([0]), 0);
      expect(resets, 0);
    });

    test('does not retry a test that fails', () async {
      expect(await run([1]), 1);
      expect(resets, 0);
    });

    test('resets and retries after a timeout', () async {
      expect(await run([null, 0]), 0);
      expect(resets, 1);
    });

    test('reports a failure on the retry', () async {
      expect(await run([null, 3]), 3);
    });

    test('fails when every attempt times out, without a last reset', () async {
      expect(await run([null, null]), isNot(0));
      expect(resets, 1);
    });
  });

  group('runLimited', () {
    test('returns the exit code of a process that ends in time', () async {
      final code = await runLimited('git', [
        '--version',
      ], limit: const Duration(seconds: 30));

      expect(code, 0);
    });

    test('stops a process that takes too long and returns null', () async {
      final stopwatch = Stopwatch()..start();
      final code = await runLimited(
        Platform.isWindows ? 'ping' : 'sleep',
        Platform.isWindows ? ['-n', '60', '127.0.0.1'] : ['60'],
        limit: const Duration(milliseconds: 500),
      );

      expect(code, isNull);
      expect(stopwatch.elapsed, lessThan(const Duration(seconds: 30)));
    });
  });
}
