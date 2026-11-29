import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'docker.dart';
import 'paperless_server.dart';

const _prefix = 'satchel-test';
const _maxAge = Duration(hours: 2);

String newProjectName(DateTime now) {
  final seconds = now.millisecondsSinceEpoch ~/ 1000;
  final random = Random.secure().nextInt(1 << 32).toRadixString(16);
  return '$_prefix-$seconds-$random';
}

/// Whether [name] is one that [newProjectName] makes.
bool isTestServerName(String name) => _name.hasMatch(name);

final _name = RegExp('^$_prefix-([0-9]+)-[0-9a-f]+\$');

/// The [projects] left behind by runs that were stopped by force.
List<String> abandonedProjects(Iterable<String> projects, DateTime now) {
  return [
    for (final project in projects)
      if (_name.firstMatch(project)?.group(1) case final seconds?)
        if (now.difference(
              DateTime.fromMillisecondsSinceEpoch(int.parse(seconds) * 1000),
            ) >
            _maxAge)
          project,
  ];
}

/// Starts [server], runs [work], and always deletes the server.
///
/// When [interrupted] completes, the result is its value, and the server is
/// deleted without waiting for the work.
Future<T> useServer<T>(
  PaperlessServer server,
  Future<T> Function(PaperlessServer server) work, {
  Account? firstUser,
  Future<T>? interrupted,
}) async {
  var stopped = false;
  final starting = server.start(firstUser: firstUser);
  Future<T> startAndWork() async {
    await starting;
    // After an interruption, nothing waits for this result.
    return stopped ? Completer<T>().future : await work(server);
  }

  try {
    return await Future.any([startAndWork(), ?interrupted]);
  } finally {
    stopped = true;
    // Deleting at the same time could leave containers behind.
    await starting.then<void>((_) {}, onError: (_) {});
    await server.delete();
  }
}

/// A disposable server that has not been started, on a free port.
Future<PaperlessServer> createTestServer(
  Docker docker,
  String directory,
) async {
  final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = socket.port;
  await socket.close();
  return PaperlessServer(
    docker: docker,
    directory: directory,
    project: newProjectName(DateTime.now()),
    port: port,
  );
}

/// Deletes servers left behind by runs that were stopped by force.
Future<void> deleteAbandoned(Docker docker, String directory) async {
  final projects = await docker.run([
    'compose',
    'ls',
    '--all',
    '--quiet',
  ], directory: directory);
  final names = projects.split('\n').map((line) => line.trim());
  for (final project in abandonedProjects(names, DateTime.now())) {
    await PaperlessServer(
      docker: docker,
      directory: directory,
      project: project,
      port: 1,
    ).delete();
  }
}
