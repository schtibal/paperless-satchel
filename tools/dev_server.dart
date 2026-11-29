// Runs a paperless-ngx server for interactive work, which keeps its data.
// Run from the repository root:
//   dart tools/dev_server.dart start | stop | reset | delete | status
import 'dart:io';

import 'src/dev_server.dart';
import 'src/docker.dart';
import 'src/seed_record.dart';

const _usage = '''
dart tools/dev_server.dart start
    Starts the server with the data it has. The first time, creates it and fills
    it with demo data.
dart tools/dev_server.dart stop
    Stops it and keeps the data.
dart tools/dev_server.dart reset
    Deletes all its data, and fills it with demo data.
dart tools/dev_server.dart delete
    Deletes it with all its data.
dart tools/dev_server.dart status
    Says whether it exists and runs, and shows its address.
''';

Future<void> main(List<String> arguments) async {
  exit(await _run(arguments));
}

Future<int> _run(List<String> arguments) async {
  final Future<void> Function(DevServer server) work;
  switch (arguments) {
    case ['start']:
      work = (server) => server.start();
    case ['stop']:
      work = (server) => server.stop();
    case ['reset']:
      work = (server) => server.reset();
    case ['delete']:
      work = (server) => server.delete();
    case ['status']:
      work = (server) => server.status();
    default:
      stderr.write(_usage);
      return 64;
  }

  RandomAccessFile? lock;
  if (arguments.single != 'status') {
    lock = _lock();
    if (lock == null) {
      stderr.writeln('Another dev_server command is running.');
      return 1;
    }
  }
  try {
    final docker = await findDocker();
    if (docker == null) {
      stderr.writeln('Docker was not found. Run "dart tools/doctor.dart".');
      return 1;
    }
    final release = await docker.keepAwake();
    try {
      final directory = Directory.fromUri(
        Directory.current.uri.resolve('tools/paperless/'),
      );
      final pinned = PinnedImages.parse(
        File.fromUri(directory.uri.resolve('compose.yaml')).readAsStringSync(),
      );
      final host = DockerHost(
        docker: docker,
        directory: directory.path,
        brokerImage: pinned.broker,
      );
      await work(DevServer(host, version: pinned.version, say: stdout.writeln));
      return 0;
    } finally {
      release();
    }
  } on Exception catch (error) {
    stderr.writeln(error);
    return 1;
  } finally {
    lock?.closeSync();
  }
}

/// Held until this program ends, however that happens. Null if another program
/// holds it. The file stays, because deleting it would allow two locks.
RandomAccessFile? _lock() {
  final file = File.fromUri(
    Directory.systemTemp.uri.resolve('satchel-dev-server.lock'),
  ).openSync(mode: FileMode.append);
  try {
    return file..lockSync();
  } on FileSystemException {
    file.closeSync();
    return null;
  }
}
