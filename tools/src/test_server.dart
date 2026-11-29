import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'docker.dart';
import 'export_files.dart';

const _prefix = 'satchel-test';
const _maxAge = Duration(hours: 2);

/// Lets tests log in as often as they like.
const unlimitedLogins = '100000/min';

/// The limit that paperless-ngx sets unless told otherwise.
const defaultLoginLimit = '5/min';

/// A user of a server that only exists during tests.
typedef Account = ({String name, String password});

/// Users in the export. Their servers accept connections from this computer
/// only, and hold nothing but made-up documents.
const Account admin = (name: 'admin', password: 'satchel-test');
const Account reader = (name: 'reader', password: 'satchel-test');

String newProjectName(DateTime now) {
  final seconds = now.millisecondsSinceEpoch ~/ 1000;
  final random = Random.secure().nextInt(1 << 32).toRadixString(16);
  return '$_prefix-$seconds-$random';
}

/// The [projects] left behind by runs that were stopped by force.
List<String> abandonedProjects(Iterable<String> projects, DateTime now) {
  final ours = RegExp('^$_prefix-([0-9]+)-[0-9a-f]+\$');
  return [
    for (final project in projects)
      if (ours.firstMatch(project)?.group(1) case final seconds?)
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
  TestServer server,
  Future<T> Function(TestServer server) work, {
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

/// One disposable paperless-ngx server.
class TestServer {
  TestServer({
    required this.docker,
    required this.directory,
    required this.project,
    required this.port,
  }) : _secretKey = _newSecret();

  /// A server that has not been started, on a free port.
  static Future<TestServer> create(Docker docker, String directory) async {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = socket.port;
    await socket.close();
    return TestServer(
      docker: docker,
      directory: directory,
      project: newProjectName(DateTime.now()),
      port: port,
    );
  }

  final Docker docker;

  /// Holds `compose.yaml` and the export.
  final String directory;
  final String project;
  final int port;
  final String _secretKey;

  Uri get url => Uri.parse('http://127.0.0.1:$port');

  /// Creates the server, or restarts it with other settings, and waits until
  /// it is healthy.
  ///
  /// A server to import into must have no [firstUser].
  Future<void> start({
    String loginLimit = unlimitedLogins,
    Account? firstUser,
  }) async {
    try {
      await _compose(
        ['up', '--detach', '--wait', '--wait-timeout', '300'],
        loginLimit: loginLimit,
        firstUser: firstUser,
      );
    } on ProcessException {
      stderr.writeln(await logs());
      rethrow;
    }
  }

  /// Fills an empty server from the export in [name].
  Future<void> importFrom(String name) async {
    const target = '/usr/src/paperless/export/seed';
    await _compose(['cp', name, 'webserver:$target']);
    await execute(['document_importer', '--no-progress-bar', target]);
  }

  /// Saves what the server holds in [name], replacing what is there.
  Future<void> exportTo(String name) async {
    const source = '/usr/src/paperless/export';
    await execute(['document_exporter', '--no-progress-bar', source]);
    final local = Directory.fromUri(Directory(directory).uri.resolve(name));
    if (local.existsSync()) local.deleteSync(recursive: true);
    await _compose(['cp', 'webserver:$source', name]);
    await tidyExport(Directory.fromUri(local.uri));
  }

  Future<String> execute(List<String> command) =>
      _compose(['exec', '--no-TTY', 'webserver', ...command]);

  /// Makes the server forget the logins that count towards the limit. The
  /// broker keeps them when the server restarts.
  Future<void> forgetLogins() async {
    await _compose(['exec', '--no-TTY', 'broker', 'valkey-cli', 'FLUSHALL']);
  }

  Future<String> logs() => _compose(['logs', '--no-color', '--tail', '200']);

  Future<void> delete() async {
    await _compose(['down', '--volumes', '--remove-orphans', '--timeout', '1']);
  }

  Future<String> _compose(
    List<String> arguments, {
    String loginLimit = unlimitedLogins,
    Account? firstUser,
  }) => docker.run(
    ['compose', '--project-name', project, ...arguments],
    directory: directory,
    variables: {
      'SATCHEL_PORT': '$port',
      'SATCHEL_SECRET_KEY': _secretKey,
      'SATCHEL_LOGIN_LIMIT': loginLimit,
      'SATCHEL_ADMIN_USER': firstUser?.name ?? '',
      'SATCHEL_ADMIN_PASSWORD': firstUser?.password ?? '',
    },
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
    await TestServer(
      docker: docker,
      directory: directory,
      project: project,
      port: 1,
    ).delete();
  }
}

String _newSecret() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
