import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/docker.dart';
import '../../tools/src/paperless_server.dart';
import '../../tools/src/test_certificates.dart';

void main() {
  late Directory folder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('satchel-test-');
    addTearDown(() => folder.deleteSync(recursive: true));
  });

  String output(Iterable<String> names) =>
      [for (final name in names) '=== $name\r\ncontent of $name\n'].join();

  test('files are split, whatever the line ends', () {
    expect(splitFiles(output(['a.pem', 'a.key'])), {
      'a.pem': 'content of a.pem\n',
      'a.key': 'content of a.key\n',
    });
    expect(splitFiles(''), isEmpty);
  });

  test('the files are saved', () async {
    await makeCertificates(_FakeServer(output(certificateFiles)), folder);

    expect(folder.listSync(), hasLength(certificateFiles.length));
    expect(
      File('${folder.path}/valid.pem').readAsStringSync(),
      'content of valid.pem\n',
    );
  });

  test('a missing file is an error', () async {
    await expectLater(
      makeCertificates(_FakeServer(output(['valid.pem'])), folder),
      throwsStateError,
    );
  });

  test('the key of the authority is not saved', () {
    expect(certificateFiles, isNot(contains('authority.key')));
  });
}

class _FakeServer extends PaperlessServer {
  _FakeServer(this._output)
    : super(
        docker: const Docker(inWsl: false),
        directory: Directory.systemTemp.path,
        project: 'satchel-test-0-0',
        port: 1,
      );

  final String _output;

  @override
  Future<String> execute(List<String> command, {String? input}) async =>
      _output;
}
