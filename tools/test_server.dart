// Runs work against a disposable paperless-ngx server.
// Run from the repository root:
//   dart tools/test_server.dart test [flutter test options]
//   dart tools/test_server.dart run <command> [arguments]
//   dart tools/test_server.dart seed
//   dart tools/test_server.dart schema
import 'dart:async';
import 'dart:io';

import 'src/api_schema.dart';
import 'src/docker.dart';
import 'src/paperless_api.dart';
import 'src/paperless_server.dart';
import 'src/seed_data.dart';
import 'src/test_certificates.dart';
import 'src/test_server.dart';

const _usage = '''
dart tools/test_server.dart test [flutter test options]
    Runs the contract tests.
dart tools/test_server.dart run <command> [arguments]
    Runs a command while a server is up. Its address, name and tokens are
    in SATCHEL_TEST_URL, SATCHEL_TEST_SERVER, SATCHEL_TEST_ADMIN_TOKEN and
    SATCHEL_TEST_READER_TOKEN. SATCHEL_TEST_CERTIFICATES is a folder with
    certificates for tests.
dart tools/test_server.dart seed
    Rebuilds tools/paperless/export through the API.
dart tools/test_server.dart schema
    Saves the parts of the API schema that the app uses in api_schema.
''';
const _export = 'export';
const _loginLimitTag = 'login-limit';

Future<void> main(List<String> arguments) async {
  switch (arguments) {
    case ['test', ...final options]:
      exitCode = await _withServer(
        (server, certificates) => _test(server, certificates, options),
      );
    case ['run', final command, ...final rest]:
      exitCode = await _withServer((server, certificates) async {
        stdout.writeln('Server: ${server.url}');
        return _run(command, rest, await _environment(server, certificates));
      });
    case ['seed']:
      exitCode = await _withServer((server, _) => _seed(server), empty: true);
    case ['schema']:
      exitCode = await _withServer((server, _) => _schema(server), empty: true);
    default:
      stderr.write(_usage);
      exitCode = 64;
  }
  // Listening for signals would keep the program running.
  exit(exitCode);
}

Future<int> _withServer(
  Future<int> Function(PaperlessServer server, Directory certificates) work, {
  bool empty = false,
}) async {
  final docker = await findDocker();
  if (docker == null) {
    stderr.writeln('Docker was not found. Run "dart tools/doctor.dart".');
    return 1;
  }
  final directory = Directory.fromUri(
    Directory.current.uri.resolve('tools/paperless/'),
  ).path;
  final release = await docker.keepAwake();
  // Deleted here, because an interruption does not wait for the work.
  final certificates = await Directory.systemTemp.createTemp(
    'satchel-certificates-',
  );
  try {
    await deleteAbandoned(docker, directory);
    final server = await createTestServer(docker, directory);
    final stopwatch = Stopwatch()..start();
    return await useServer(
      server,
      (server) => _showingLogs(server, () async {
        if (!empty) await server.importFrom(_export);
        stdout.writeln('Server ready in ${stopwatch.elapsed.inSeconds} s.');
        return work(server, certificates);
      }),
      firstUser: empty ? admin : null,
      interrupted: _interruption(),
    );
  } on ProcessException catch (error) {
    stderr.writeln(error);
    return 1;
  } finally {
    await certificates.delete(recursive: true);
    release();
  }
}

/// Completes with exit code 130 on Ctrl+C, so that the server can be deleted.
/// Further signals are ignored, so that nothing interrupts that.
Future<int> _interruption() {
  final interrupted = Completer<int>();
  for (final signal in [
    ProcessSignal.sigint,
    if (!Platform.isWindows) ProcessSignal.sigterm,
  ]) {
    // This lasts until the program exits.
    // ignore: cancel_subscriptions
    signal.watch().listen((_) {
      if (interrupted.isCompleted) return;
      stderr.writeln('Stopping the server.');
      interrupted.complete(130);
    });
  }
  return interrupted.future;
}

/// Shows the server's logs if [work] fails unexpectedly.
Future<int> _showingLogs(
  PaperlessServer server,
  Future<int> Function() work,
) async {
  try {
    return await work();
  } on Object {
    stderr.writeln(await server.logs());
    rethrow;
  }
}

Future<int> _test(
  PaperlessServer server,
  Directory certificates,
  List<String> options,
) async {
  final environment = await _environment(server, certificates);
  Future<int> tests(List<String> tagOptions) => _run('flutter', [
    'test',
    '--no-pub',
    'contract_test',
    ...tagOptions,
    ...options,
  ], environment);

  final codes = [
    await tests(['--exclude-tags', _loginLimitTag]),
  ];
  // The same server, with the limit it has by default.
  await server.forgetLogins();
  await server.start(loginLimit: defaultLoginLimit);
  codes.add(await tests(['--tags', _loginLimitTag]));
  return combineExitCodes(codes, filtered: options.isNotEmpty);
}

/// The exit code for several test runs. When the tests are [filtered], a run
/// may have none, as long as another has some.
int combineExitCodes(List<int> codes, {required bool filtered}) {
  const noTests = 79;
  final relevant = codes.where((code) => !filtered || code != noTests);
  if (relevant.isEmpty) return noTests;
  return relevant.firstWhere((code) => code != 0, orElse: () => 0);
}

Future<int> _seed(PaperlessServer server) async {
  final login = PaperlessApi(server.url);
  final token = await login.login(admin.name, admin.password);
  await buildSeedData(PaperlessApi(server.url, token: token));
  await server.exportTo(_export);
  return 0;
}

Future<int> _schema(PaperlessServer server) async {
  final schema = extractSchema(await serverSchema(server.url));
  await File(savedSchema).writeAsString(schemaText(schema));
  return 0;
}

/// The export has no tokens, so each server needs logins. Tests share these,
/// because logins are limited by default.
Future<Map<String, String>> _environment(
  PaperlessServer server,
  Directory certificates,
) async {
  await makeCertificates(server, certificates);
  final api = PaperlessApi(server.url);
  return {
    'SATCHEL_TEST_URL': '${server.url}',
    'SATCHEL_TEST_SERVER': server.project,
    'SATCHEL_TEST_CERTIFICATES': certificates.path,
    'SATCHEL_TEST_ADMIN_TOKEN': await api.login(admin.name, admin.password),
    'SATCHEL_TEST_READER_TOKEN': await api.login(reader.name, reader.password),
  };
}

Future<int> _run(
  String executable,
  List<String> arguments,
  Map<String, String> environment,
) async {
  final process = await Process.start(
    executable,
    arguments,
    environment: environment,
    // On Windows, flutter and dart are batch files and need a shell.
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
  );
  return process.exitCode;
}
