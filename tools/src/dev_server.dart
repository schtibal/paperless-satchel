import 'dart:async';
import 'dart:io';

import 'docker.dart';
import 'paperless_server.dart';
import 'seed_record.dart';
import 'server_name.dart';

/// The Compose project of the dev server, and the name it shows. Disposable
/// servers never have it.
const devProject = 'satchel-dev';
const devPort = 8010;

/// The folder in `tools/paperless` that fills the dev server. It can differ from
/// the one that tests use.
const _demoData = 'export';

/// Something the user can solve. Nothing was changed.
class DevServerProblem implements Exception {
  const DevServerProblem(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What [DevServer] needs from this computer.
abstract interface class DevServerHost {
  /// Whether any part of the server exists, even without containers.
  Future<bool> hasServer();

  /// The record of a completely filled server, or null if there is certainly
  /// none. Throws if that is not certain.
  Future<String?> readRecord();

  Future<bool> isRunning();
  Future<bool> isPortUsed();

  /// Creates the server if necessary, and waits until it is healthy.
  Future<void> start(String secretKey);

  /// Fills an empty server with the demo data.
  Future<void> fill();

  /// Must either write all of [text] or nothing.
  Future<void> writeRecord(String text);

  /// Keeps WSL running until the server stops, in a window that shows [notice].
  Future<void> keepAwake(String notice);

  /// Throws if the server cannot be reached at its address.
  Future<void> checkReachable();

  Future<void> stop();

  /// Deletes the server with all its data.
  Future<void> delete();
}

/// The rules for the server that is kept. Data is deleted only by [reset] and
/// [delete], or if it was certainly never complete.
class DevServer {
  DevServer(
    this._host, {
    required this.version,
    required this.say,
    this.newSecretKey = _newSecretKey,
  });

  final DevServerHost _host;

  /// The paperless-ngx version that the Compose file pins.
  final String version;
  final void Function(String message) say;
  final String Function() newSecretKey;

  Future<void> start() async {
    final text = await _host.readRecord();
    if (text == null) return _replace();

    final record = SeedRecord.parse(text);
    if (_complaint(record) case final complaint?) {
      throw DevServerProblem(complaint);
    }
    await _requirePort();
    await _host.start(record!.secretKey);
    await _open();
  }

  Future<void> reset() => _replace();

  Future<void> stop() async {
    if (!await _host.hasServer()) return say(_none);
    await _host.stop();
    say('Stopped. Its data is kept.');
  }

  Future<void> delete() async {
    if (!await _host.hasServer()) return say(_none);
    await _host.delete();
    say('Deleted.');
  }

  Future<void> status() async {
    if (!await _host.hasServer()) return say(_none);
    final text = await _host.readRecord();
    if (text == null) {
      return say('The dev server was not filled completely. Run "start".');
    }
    final record = SeedRecord.parse(text);
    final state = await _host.isRunning() ? 'Running' : 'Stopped';
    say('$state, paperless-ngx ${record?.version ?? 'of unknown version'}.');
    if (_complaint(record) case final complaint?) say(complaint);
    _describe();
  }

  Future<void> _replace() async {
    await _requirePort();
    if (await _host.hasServer()) {
      say('Deleting the existing server.');
      await _host.delete();
    }
    say('Creating the server and filling it with demo data.');
    final record = SeedRecord(version: version, secretKey: newSecretKey());
    await _host.start(record.secretKey);
    await _host.fill();
    await _host.writeRecord(record.text);
    await _open();
  }

  Future<void> _open() async {
    await _host.keepAwake(_notice);
    await _host.checkReachable();
    say('Running, paperless-ngx $version.');
    _describe();
  }

  /// Docker inside WSL cannot see what uses a port on Windows.
  Future<void> _requirePort() async {
    if (await _host.isRunning() || !await _host.isPortUsed()) return;
    throw const DevServerProblem(
      'Another program uses port $devPort. Stop it, then try again.',
    );
  }

  String? _complaint(SeedRecord? record) {
    if (record == null) {
      return 'The record of what made the data cannot be read. "reset" deletes '
          'the data and starts again.';
    }
    if (record.version == version) return null;
    return 'The data was made by paperless-ngx ${record.version}, and '
        'tools/paperless/compose.yaml has $version. "reset" deletes the data '
        'and starts again.';
  }

  void _describe() => _details.forEach(say);

  List<String> get _details => [
    '  Address   http://127.0.0.1:$devPort',
    '  Emulator  http://10.0.2.2:$devPort',
    '  Phone     adb reverse tcp:$devPort tcp:$devPort, then the address',
    '  Users     ${admin.name} and ${reader.name}',
    '  Password  ${admin.password}',
  ];

  /// Starts with the sequence that sets a terminal window's title.
  String get _notice => [
    '\x1b]0;Paperless Satchel demo server\x07',
    'Paperless Satchel: paperless-ngx server with demo data, for development.',
    'It has made-up documents only. Do not add real ones.',
    '',
    ..._details,
    '',
    'This window keeps WSL, and so the server, running. It closes by itself after',
    '  dart tools/dev_server.dart stop',
    'Closing this window can stop the server. Its data is kept.',
    '',
  ].join('\n');
}

const _none = 'There is no dev server. Run "start".';

String _newSecretKey() => newSecretKey();

/// The dev server in Docker.
class DockerHost implements DevServerHost {
  DockerHost({
    required this.docker,
    required this.directory,
    required this.brokerImage,
  });

  final Docker docker;

  /// Holds `compose.yaml` and the demo data.
  final String directory;

  /// Has the commands to read a volume.
  final String brokerImage;

  static const _dataVolume = '${devProject}_data';
  static const _recordName = 'satchel-seed.txt';
  static const _recordPath = '/usr/src/paperless/data/$_recordName';
  static const _ours = 'label=com.docker.compose.project=$devProject';

  PaperlessServer _server([String? secretKey]) => PaperlessServer(
    docker: docker,
    directory: directory,
    project: devProject,
    port: devPort,
    secretKey: secretKey,
  );

  @override
  Future<bool> hasServer() async =>
      (await _lines(['volume', 'ls', '--quiet', '--filter', _ours]))
          .isNotEmpty ||
      (await _lines(['ps', '--all', '--quiet', '--filter', _ours])).isNotEmpty;

  @override
  Future<String?> readRecord() async {
    // Naming a volume that does not exist would create it.
    if (!await _hasDataVolume()) return null;
    // Not read by the server, which may be stopped, or of another version that
    // would change the data. Finding nothing is no error, unlike all else.
    final text = await _run([
      ...['run', '--rm', '--network', 'none'],
      ...['--volume', '$_dataVolume:/seed:ro', '--entrypoint', 'find'],
      brokerImage,
      ...['/seed', '-maxdepth', '1', '-name', _recordName],
      ...['-exec', 'cat', '{}', ';'],
    ]);
    return text.isEmpty ? null : text;
  }

  @override
  Future<bool> isRunning() async => (await _lines([
    ...['ps', '--quiet', '--filter', _ours],
    ...['--filter', 'label=com.docker.compose.service=webserver'],
  ])).isNotEmpty;

  @override
  Future<bool> isPortUsed() async {
    try {
      final socket = await Socket.connect(
        InternetAddress.loopbackIPv4,
        devPort,
        timeout: const Duration(seconds: 2),
      );
      socket.destroy();
      return true;
    } on SocketException {
      return false;
    }
  }

  @override
  Future<void> start(String secretKey) => _server(secretKey).start();

  @override
  Future<void> fill() => _server().importFrom(_demoData);

  @override
  Future<void> writeRecord(String text) async {
    final server = _server();
    const unfinished = '$_recordPath.unfinished';
    await server.compose([
      ...['exec', '--no-TTY', 'webserver', 'tee', unfinished],
    ], input: text);
    await server.execute(['sync']);
    await server.execute(['mv', unfinished, _recordPath]);
  }

  @override
  Future<void> keepAwake(String notice) =>
      docker.keepAwakeUntilStopped('$devProject-webserver-1', notice);

  @override
  Future<void> checkReachable() async {
    final url = _server().url;
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (true) {
      try {
        if (await serverShowsName(url, devProject)) return;
      } on IOException {
        // WSL may need a moment to pass on the port.
      }
      if (DateTime.now().isAfter(deadline)) {
        throw const DevServerProblem(
          'The server is running, but does not answer at port $devPort.',
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  @override
  Future<void> stop() async {
    await _server().compose(['stop']);
  }

  @override
  Future<void> delete() async {
    // First, so that a server whose deletion was interrupted is not taken for a
    // complete one.
    if (await _hasDataVolume()) {
      await _run([
        ...['run', '--rm', '--network', 'none'],
        ...['--volume', '$_dataVolume:/seed', '--entrypoint', 'rm'],
        brokerImage,
        ...['-f', '/seed/$_recordName'],
      ]);
    }
    await _server().delete();
  }

  Future<bool> _hasDataVolume() async =>
      (await _lines(['volume', 'ls', '--quiet'])).contains(_dataVolume);

  Future<String> _run(List<String> arguments) =>
      docker.run(arguments, directory: directory);

  Future<List<String>> _lines(List<String> arguments) async => [
    for (final line in (await _run(arguments)).split('\n'))
      if (line.trim() case final text when text.isNotEmpty) text,
  ];
}
