@Tags(['contract'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import 'support/server.dart';

void main() {
  const export = 'tools/paperless/export';
  final manifest = File('$export/manifest.json').readAsStringSync();
  final records = (jsonDecode(manifest) as List<Object?>)
      .cast<Map<String, Object?>>();

  test('documents keep their IDs, titles and files', () async {
    final documents = records
        .where((record) => record['model'] == 'documents.document')
        .where((record) => _fields(record)['deleted_at'] == null);
    expect(documents, isNotEmpty);

    for (final record in documents) {
      final path = 'documents/${record['pk']}/';
      final document = expectStatus(await adminApi.get(path), 200).object;
      expect(document['title'], _fields(record)['title']);

      final original = await adminApi.get('${path}download/', {
        'original': 'true',
      });
      final exported = File('$export/${record['__exported_file_name__']}');
      expect(original.bytes, exported.readAsBytesSync());
    }
  });

  test('users keep their IDs', () async {
    final users = expectStatus(await adminApi.get('users/'), 200).results;
    final ids = {for (final user in users) user['username']: user['id']};

    for (final record in records) {
      if (record['model'] != 'auth.user') continue;
      expect(ids[_fields(record)['username']], record['pk']);
    }
  });

  test('the trash is kept', () async {
    final trash = expectStatus(await adminApi.get('trash/'), 200).results;

    expect(trash.map((item) => item['title']), contains('In the trash'));
  });

  test('the export has no tokens', () {
    final models = {for (final record in records) '${record['model']}'};

    expect(models.where((model) => model.contains('token')), isEmpty);
  });
}

Map<String, Object?> _fields(Map<String, Object?> record) =>
    record['fields']! as Map<String, Object?>;
