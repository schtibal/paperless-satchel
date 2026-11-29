import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/dev_server.dart';
import '../../tools/src/docker.dart';
import '../../tools/src/seed_record.dart';
import '../../tools/src/test_server.dart';

void main() {
  late _FakeHost host;
  late DevServer server;
  late List<String> messages;

  setUp(() {
    host = _FakeHost();
    messages = [];
    server = DevServer(
      host,
      version: '3.5.1',
      newSecretKey: () => 'ab' * 32,
      say: messages.add,
    );
  });

  const filling = ['start ab', 'fill', 'record', 'hold', 'check'];

  group('start', () {
    test('creates and fills a server', () async {
      await server.start();

      expect(host.events, filling);
      expect(SeedRecord.parse(host.record!)!.version, '3.5.1');
    });

    test('starts a filled server with its own key and data', () async {
      host.filled(key: 'cd' * 32);
      await server.start();

      expect(host.events, ['start cd', 'hold', 'check']);
    });

    test('uses data that has no containers', () async {
      host
        ..filled()
        ..running = false;
      await server.start();

      expect(host.events, isNot(contains('delete')));
    });

    test('does not use a server that was not filled completely', () async {
      host.exists = true;
      await server.start();

      expect(host.events, ['delete', ...filling]);
    });

    for (final step in ['start ab', 'fill', 'record']) {
      test('after a failure in "$step", fills a new one', () async {
        host.failAt = step;
        await expectLater(server.start(), throwsA(isA<ProcessException>()));
        expect(host.record, isNull);

        host
          ..failAt = null
          ..events.clear();
        await server.start();
        expect(host.events, ['delete', ...filling]);
      });
    }

    test('a failure after filling keeps the data', () async {
      host.failAt = 'check';
      await expectLater(server.start(), throwsA(isA<ProcessException>()));

      host
        ..failAt = null
        ..events.clear();
      await server.start();
      expect(host.events, isNot(contains('delete')));
    });

    test('refuses data of another version, and changes nothing', () async {
      host.filled(version: '3.4.0');

      await expectLater(
        server.start(),
        _problem(
          allOf(contains('3.4.0'), contains('3.5.1'), contains('reset')),
        ),
      );
      expect(host.events, isEmpty);
    });

    test('refuses an unreadable record, and changes nothing', () async {
      host
        ..exists = true
        ..record = 'something';

      await expectLater(server.start(), _problem(contains('reset')));
      expect(host.events, isEmpty);
    });

    test('does not take a failure of Docker for a missing record', () async {
      host
        ..filled()
        ..readError = const ProcessException('docker', []);

      await expectLater(server.start(), throwsA(isA<ProcessException>()));
      expect(host.events, isEmpty);
    });

    test('refuses a port that is in use, and changes nothing', () async {
      for (final prepare in [() {}, () => host.exists = true, host.filled]) {
        prepare();
        host
          ..running = false
          ..portUsed = true;
        await expectLater(server.start(), _problem(contains('8010')));
      }
      expect(host.events, isEmpty);
    });

    test('expects its own port to be in use while it runs', () async {
      host
        ..filled()
        ..running = true
        ..portUsed = true;
      await server.start();

      expect(host.events, contains('check'));
    });
  });

  test('the window says what it is for, and how to log in', () async {
    await server.start();

    expect(
      host.notice,
      allOf([
        contains('Paperless Satchel'),
        contains('demo'),
        contains('http://127.0.0.1:8010'),
        contains('admin'),
        contains('reader'),
        contains('satchel-test'),
        contains('dart tools/dev_server.dart stop'),
        contains('Closing this window'),
      ]),
    );
    expect(host.notice, isNot(contains('ab' * 32)));
  });

  group('reset', () {
    test('deletes everything and fills a new server', () async {
      host.filled(key: 'cd' * 32);
      await server.reset();

      expect(host.events, ['delete', ...filling]);
    });

    test('works for another version and for an unreadable record', () async {
      host.filled(version: '3.4.0');
      await server.reset();
      host.record = 'something';
      await server.reset();

      expect(host.events.where((event) => event == 'delete'), hasLength(2));
    });

    test('keeps the data when another program uses the port', () async {
      host
        ..filled()
        ..running = false
        ..portUsed = true;

      await expectLater(server.reset(), _problem(contains('8010')));
      expect(host.events, isEmpty);
    });

    test('creates a server when there is none', () async {
      await server.reset();
      expect(host.events, filling);
    });
  });

  group('stop', () {
    test('keeps the data', () async {
      host.filled();
      await server.stop();

      expect(host.events, ['stop']);
      expect(host.record, isNotNull);
    });

    test('does nothing when there is no server', () async {
      await server.stop();
      expect(host.events, isEmpty);
    });
  });

  group('delete', () {
    test('deletes a server in any state', () async {
      host.filled(version: '3.4.0');
      await server.delete();
      expect(host.events, ['delete']);
    });

    test('does nothing when there is no server', () async {
      await server.delete();
      expect(host.events, isEmpty);
    });
  });

  group('status', () {
    Future<String> status() async {
      messages.clear();
      await server.status();
      return messages.join('\n');
    }

    test('describes each state and changes nothing', () async {
      expect(await status(), contains('no dev server'));

      host.exists = true;
      expect(await status(), contains('not filled completely'));

      host.filled();
      expect(
        await status(),
        allOf(contains('Stopped'), contains('http://127.0.0.1:8010')),
      );

      host.running = true;
      expect(await status(), contains('Running'));

      host.filled(version: '3.4.0');
      expect(await status(), allOf(contains('3.4.0'), contains('reset')));

      host.record = 'something';
      expect(await status(), contains('reset'));
      expect(host.events, isEmpty);
    });

    test('does not show the secret key', () async {
      host.filled(key: 'cd' * 32);
      expect(await status(), isNot(contains('cdcd')));
    });
  });

  test('is never taken for a disposable server', () {
    expect(isTestServerName(devProject), isFalse);
    expect(abandonedProjects([devProject], DateTime(2100)), isEmpty);
  });

  group('DockerHost', () {
    test('finds the record only in its own data volume', () async {
      final docker = _FakeDocker()
        ..volumes = 'other_data\nsatchel-dev_data_2\n';
      expect(await docker.host.readRecord(), isNull);
      expect(docker.commands.where((c) => c.first == 'run'), isEmpty);

      docker
        ..volumes = 'satchel-dev_data\n'
        ..record = 'text';
      expect(await docker.host.readRecord(), 'text');
      expect(
        docker.commands.last,
        contains('satchel-dev_data:/seed:ro'),
        reason: 'reading must not change the data',
      );
    });

    test('an empty answer means that there is no record', () async {
      final docker = _FakeDocker()..volumes = 'satchel-dev_data\n';
      expect(await docker.host.readRecord(), isNull);
    });

    test(
      'deleting starts with the record, in case it is interrupted',
      () async {
        final docker = _FakeDocker()..volumes = 'satchel-dev_data\n';
        await docker.host.delete();

        final changes = docker.commands
            .where((command) => command.first != 'volume')
            .toList();
        expect(changes, hasLength(2));
        expect(
          changes.first,
          containsAllInOrder(['satchel-dev_data:/seed', 'rm', '-f']),
        );
        expect(changes.last, containsAllInOrder(['satchel-dev', 'down']));
      },
    );

    test('a volume without a container is a server', () async {
      final docker = _FakeDocker()..volumes = 'satchel-dev_data\n';
      expect(await docker.host.hasServer(), isTrue);

      docker.volumes = '';
      expect(await docker.host.hasServer(), isFalse);
    });
  });
}

Matcher _problem(Object text) =>
    throwsA(isA<DevServerProblem>().having((p) => p.message, 'message', text));

class _FakeHost implements DevServerHost {
  bool _exists = false;
  String? record;
  bool running = false;
  bool portUsed = false;
  String? failAt;
  Exception? readError;
  String? notice;
  final events = <String>[];

  void filled({String version = '3.5.1', String? key}) {
    _exists = true;
    record = SeedRecord(version: version, secretKey: key ?? 'ab' * 32).text;
  }

  void _do(String event) {
    events.add(event);
    if (event == failAt) throw const ProcessException('docker', []);
  }

  set exists(bool value) => _exists = value;

  @override
  Future<bool> hasServer() async => _exists;

  @override
  Future<String?> readRecord() async {
    if (readError case final error?) throw error;
    return record;
  }

  @override
  Future<bool> isRunning() async => running;

  @override
  Future<bool> isPortUsed() async => portUsed;

  @override
  Future<void> start(String secretKey) async {
    _exists = true;
    _do('start ${secretKey.substring(0, 2)}');
  }

  @override
  Future<void> fill() async => _do('fill');

  @override
  Future<void> writeRecord(String text) async {
    _do('record');
    record = text;
  }

  @override
  Future<void> keepAwake(String notice) async {
    this.notice = notice;
    _do('hold');
  }

  @override
  Future<void> checkReachable() async => _do('check');

  @override
  Future<void> stop() async => _do('stop');

  @override
  Future<void> delete() async {
    _do('delete');
    _exists = false;
    record = null;
    running = false;
  }
}

class _FakeDocker extends Docker {
  _FakeDocker() : super(inWsl: false);

  String volumes = '';
  String record = '';
  final commands = <List<String>>[];

  late final host = DockerHost(
    docker: this,
    directory: Directory.systemTemp.path,
    brokerImage: 'valkey',
  );

  @override
  Future<String> run(
    List<String> arguments, {
    required String directory,
    Map<String, String> variables = const {},
    String? input,
  }) async {
    commands.add(arguments);
    return switch (arguments.first) {
      'volume' => volumes,
      'run' => record,
      _ => '',
    };
  }
}
