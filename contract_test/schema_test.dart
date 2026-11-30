@Tags(['contract'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/api_schema.dart';
import 'support/server.dart';

void main() {
  test('the saved schema is that of the server', () async {
    expect(
      jsonDecode(File(savedSchema).readAsStringSync()),
      extractSchema(await serverSchema(serverUrl)),
      reason: 'Run "dart tools/test_server.dart schema".',
    );
  });
}
