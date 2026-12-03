import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/field_names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/field_names.dart';

import '../../../support/fake_http_client.dart';
import '../../../support/schema_samples.dart';

/// What the server has of each kind.
final _lists = <String, List<Map<String, Object?>>>{
  'document_types': [
    {'id': 4, 'name': 'Invoice'},
  ],
  'storage_paths': [
    {'id': 2, 'name': 'Archive'},
  ],
  'users': [
    {'id': 1, 'username': 'admin'},
    {'id': 3, 'username': 'jdoe'},
  ],
  'custom_fields': [
    {
      'id': 5,
      'name': 'Amount',
      'data_type': 'monetary',
      'extra_data': {'default_currency': 'EUR'},
    },
    {
      'id': 6,
      'name': 'Status',
      'data_type': 'select',
      'extra_data': {
        'select_options': [
          {'id': 'a1', 'label': 'Open'},
          {'id': 'b2', 'label': 'Paid'},
        ],
      },
    },
    {'id': 7, 'name': 'Future', 'data_type': 'hologram', 'extra_data': null},
  ],
};

const _expected = FieldNames(
  documentTypes: {4: 'Invoice'},
  storagePaths: {2: 'Archive'},
  users: {1: 'admin', 3: 'jdoe'},
  customFields: {
    5: CustomFieldDefinition(
      id: 5,
      name: 'Amount',
      type: CustomFieldType.monetary,
      currency: 'EUR',
    ),
    6: CustomFieldDefinition(
      id: 6,
      name: 'Status',
      type: CustomFieldType.select,
      options: {'a1': 'Open', 'b2': 'Paid'},
    ),
    7: CustomFieldDefinition(id: 7, name: 'Future'),
  },
);

void main() {
  late FakeHttpClient http;
  late AccountDatabase database;
  late FieldNamesRepository repository;
  late Set<String> refused;
  late Set<String> failing;
  late int pageSize;

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    refused = {};
    failing = {};
    pageSize = 0;
    http = FakeHttpClient()
      ..answer = (request) {
        final kind = request.url.pathSegments.reversed.skip(1).first;
        if (refused.contains(kind)) return answer(403, '{"detail":"No."}');
        if (failing.contains(kind)) return answer(500, '{}');
        final query = request.url.queryParameters;
        final size = int.parse(query['page_size']!);
        pageSize = size;
        final all = _lists[kind]!;
        final start = (int.parse(query['page']!) - 1) * size;
        return answer(
          200,
          jsonEncode({
            'count': all.length,
            'next': start + size < all.length ? 'http://x/?page=next' : null,
            'results': all.skip(start).take(size).toList(),
          }),
        );
      };
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    repository = FieldNamesRepository(
      client: ApiClient(
        serverUrl: Uri.parse('https://docs.example.com'),
        httpClient: http,
        token: 'token',
      ),
      database: database,
    );
  });

  test('the lists fit the saved schema', () {
    for (final (schema, fields) in [
      ('DocumentType', ['id', 'name']),
      ('StoragePath', ['id', 'name']),
      ('User', ['id', 'username']),
      ('CustomField', ['id', 'name', 'data_type', 'extra_data']),
    ]) {
      final properties = readSchema(schema)['properties']! as Map;
      expect(properties.keys, containsAll(fields), reason: schema);
    }
  });

  test('there are none at first', () async {
    expect(await repository.cached(), const FieldNames());
  });

  test('all kinds are read and kept', () async {
    expect(await repository.fetch(), _expected);
    expect(await repository.cached(), _expected);
    expect(
      {for (final request in http.requests) request.url.pathSegments[1]},
      {'document_types', 'storage_paths', 'users', 'custom_fields'},
    );
  });

  test('all pages are read', () async {
    final users = _lists['users']!;
    _lists['users'] = [
      for (var id = 1; id <= 250; id++) {'id': id, 'username': 'user$id'},
    ];
    addTearDown(() => _lists['users'] = users);
    final names = await repository.fetch();
    expect(names.users, hasLength(250));
    expect(pageSize, greaterThanOrEqualTo(100));
  });

  test('a kind that the user may not see has none', () async {
    await repository.fetch();
    refused.add('users');
    final names = await repository.fetch();
    expect(names.users, isEmpty);
    expect(names.documentTypes, _expected.documentTypes);
  });

  test('a kind that fails keeps what the device has', () async {
    await repository.fetch();
    failing.add('custom_fields');
    await expectLater(repository.fetch(), throwsA(isA<ServerErrorException>()));
    expect(await repository.cached(), _expected);
  });

  test('what was kept and cannot be read is none', () async {
    await database.setSetting('field_names', 'not json');
    expect(await repository.cached(), const FieldNames());
  });
}
