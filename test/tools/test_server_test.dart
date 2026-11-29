import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/docker.dart';
import '../../tools/src/paperless_server.dart';
import '../../tools/src/test_server.dart';
import '../../tools/test_server.dart';

void main() {
  final now = DateTime.utc(2026, 11, 29, 12);

  group('project names', () {
    test('are unique', () {
      expect(newProjectName(now), isNot(newProjectName(now)));
    });

    test('are recognized, and no others are', () {
      expect(isTestServerName(newProjectName(now)), isTrue);
      const others = ['satchel-dev', 'satchel-test', 'x satchel-test-1-a', ''];
      for (final other in others) {
        expect(isTestServerName(other), isFalse, reason: other);
      }
    });

    test('are valid for Compose', () {
      expect(newProjectName(now), matches(RegExp(r'^[a-z0-9][a-z0-9_-]*$')));
    });
  });

  group('abandonedProjects', () {
    final old = newProjectName(now.subtract(const Duration(hours: 3)));
    final recent = newProjectName(now.subtract(const Duration(hours: 1)));

    test('finds old test servers only', () {
      expect(abandonedProjects([old, recent], now), [old]);
    });

    test('never includes projects that are not ours', () {
      const others = [
        'paperless',
        'satchel-dev',
        'satchel-test',
        'satchel-test-x-y',
      ];

      expect(abandonedProjects(others, now), isEmpty);
    });
  });

  group('combineExitCodes', () {
    test('reports the first failure', () {
      expect(combineExitCodes([0, 1], filtered: false), 1);
      expect(combineExitCodes([0, 0], filtered: false), 0);
    });

    test('allows a run without tests only when filtered', () {
      expect(combineExitCodes([0, 79], filtered: true), 0);
      expect(combineExitCodes([1, 79], filtered: true), 1);
      expect(combineExitCodes([79, 79], filtered: true), 79);
      expect(combineExitCodes([0, 79], filtered: false), 79);
    });
  });

  group('useServer', () {
    late _FakeServer server;

    setUp(() => server = _FakeServer());

    test('deletes the server afterwards', () async {
      expect(await useServer(server, (_) async => 7), 7);
      expect(server.events, ['start', 'delete']);
    });

    test('deletes the server when the work fails', () async {
      await expectLater(
        useServer<void>(server, (_) async => throw StateError('work')),
        throwsStateError,
      );
      expect(server.events, ['start', 'delete']);
    });

    test('deletes what was created when the start fails', () async {
      server.startError = const ProcessException('docker', []);

      await expectLater(
        useServer<void>(server, (_) async => fail('must not run')),
        throwsA(isA<ProcessException>()),
      );
      expect(server.events, ['start', 'delete']);
    });

    test(
      'when interrupted, deletes the server without waiting for the work',
      () async {
        final interrupted = Completer<int>();
        final result = useServer(server, (_) {
          interrupted.complete(130);
          return Completer<int>().future;
        }, interrupted: interrupted.future);

        expect(await result, 130);
        expect(server.events, ['start', 'delete']);
      },
    );

    test('when interrupted, lets the start end before deleting', () async {
      final started = Completer<void>();
      server.startUntil = started.future;
      final result = useServer(
        server,
        (_) async => fail('must not run'),
        interrupted: Future.value(130),
      );
      await pumpEventQueue();
      expect(server.events, ['start']);

      started.complete();
      expect(await result, 130);
      expect(server.events, ['start', 'delete']);
    });

    test('reports a failure to delete', () async {
      server.deleteError = const ProcessException('docker', []);

      await expectLater(
        useServer(server, (_) async => 0),
        throwsA(isA<ProcessException>()),
      );
    });
  });
}

class _FakeServer extends PaperlessServer {
  _FakeServer()
    : super(
        docker: const Docker(inWsl: false),
        directory: Directory.systemTemp.path,
        project: 'satchel-test-0-0',
        port: 1,
      );

  final events = <String>[];
  Exception? startError;
  Future<void>? startUntil;
  Exception? deleteError;

  @override
  Future<void> start({String loginLimit = '', Account? firstUser}) async {
    events.add('start');
    await startUntil;
    if (startError case final error?) throw error;
  }

  @override
  Future<void> delete() async {
    events.add('delete');
    if (deleteError case final error?) throw error;
  }
}
