import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'docker.dart';
import 'export_files.dart';

/// Allows as many logins as anyone likes.
const unlimitedLogins = '100000/min';

/// The limit that paperless-ngx sets unless told otherwise.
const defaultLoginLimit = '5/min';

/// A user of a server with made-up data.
typedef Account = ({String name, String password});

/// Users in the export. Their servers accept connections from this computer
/// only, and hold nothing but made-up documents.
const Account admin = (name: 'admin', password: 'satchel-test');
const Account reader = (name: 'reader', password: 'satchel-test');

/// One paperless-ngx server, made from `compose.yaml`.
class PaperlessServer {
  PaperlessServer({
    required this.docker,
    required this.directory,
    required this.project,
    required this.port,
    String? secretKey,
  }) : secretKey = secretKey ?? newSecretKey();

  final Docker docker;

  /// Holds `compose.yaml` and the export.
  final String directory;

  /// The Compose project. The server shows it as its name.
  final String project;
  final int port;
  final String secretKey;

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
      await compose(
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
    await compose(['cp', name, 'webserver:$target']);
    await execute(['document_importer', '--no-progress-bar', target]);
  }

  /// Saves what the server holds in [name], replacing what is there.
  Future<void> exportTo(String name) async {
    const source = '/usr/src/paperless/export';
    await execute(['document_exporter', '--no-progress-bar', source]);
    final local = Directory.fromUri(Directory(directory).uri.resolve(name));
    if (local.existsSync()) local.deleteSync(recursive: true);
    await compose(['cp', 'webserver:$source', name]);
    await tidyExport(Directory.fromUri(local.uri));
  }

  Future<String> execute(List<String> command, {String? input}) =>
      compose(['exec', '--no-TTY', 'webserver', ...command], input: input);

  /// Makes the server forget the logins that count towards the limit. The
  /// broker keeps them when the server restarts.
  Future<void> forgetLogins() async {
    await compose(['exec', '--no-TTY', 'broker', 'valkey-cli', 'FLUSHALL']);
  }

  Future<String> logs() => compose(['logs', '--no-color', '--tail', '200']);

  Future<void> delete() async {
    await compose(['down', '--volumes', '--remove-orphans', '--timeout', '1']);
  }

  /// Runs `docker compose` for this server, and sends it [input] if there is any.
  Future<String> compose(
    List<String> arguments, {
    String? input,
    String loginLimit = unlimitedLogins,
    Account? firstUser,
  }) => docker.run(
    ['compose', '--project-name', project, ...arguments],
    directory: directory,
    input: input,
    variables: {
      'SATCHEL_PORT': '$port',
      'SATCHEL_SERVER_NAME': project,
      'SATCHEL_SECRET_KEY': secretKey,
      'SATCHEL_LOGIN_LIMIT': loginLimit,
      'SATCHEL_ADMIN_USER': firstUser?.name ?? '',
      'SATCHEL_ADMIN_PASSWORD': firstUser?.password ?? '',
    },
  );
}

/// A secret key for a new server.
String newSecretKey() {
  final random = Random.secure();
  return [
    for (var i = 0; i < 32; i++)
      random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();
}
