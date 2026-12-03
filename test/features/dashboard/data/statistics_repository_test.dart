import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/dashboard/data/statistics_repository.dart';
import 'package:paperless_satchel/features/dashboard/domain/statistics.dart';

import '../../../support/fake_http_client.dart';

const _answer =
    '{"documents_total":12,"documents_inbox":3,"inbox_tag":1,'
    '"inbox_tags":[1,7],"document_file_type_counts":['
    '{"mime_type":"application/pdf","mime_type_count":9},'
    '{"mime_type":"image/png","mime_type_count":3}],'
    '"character_count":4567,"tag_count":4,"correspondent_count":2,'
    '"document_type_count":1,"storage_path_count":0,"current_asn":42}';

const _expected = Statistics(
  documentsTotal: 12,
  documentsInbox: 3,
  inboxTags: [1, 7],
  characterCount: 4567,
  currentAsn: 42,
  fileTypes: [
    (mimeType: 'application/pdf', count: 9),
    (mimeType: 'image/png', count: 3),
  ],
);

void main() {
  late FakeHttpClient http;
  late AccountDatabase database;
  late StatisticsRepository repository;

  setUp(() {
    final warned = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    addTearDown(
      () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = warned,
    );
    http = FakeHttpClient()..answer = (_) => answer(200, _answer);
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
    repository = StatisticsRepository(
      client: ApiClient(
        serverUrl: Uri.parse('https://docs.example.com'),
        httpClient: http,
        token: 'token',
      ),
      database: database,
    );
  });

  test('none at first', () async {
    expect(await repository.cached(), isNull);
  });

  test('are read and kept', () async {
    expect(await repository.fetch(), _expected);
    expect(http.requests.single.url.path, '/api/statistics/');
    expect(await repository.cached(), _expected);
  });

  test('without an inbox tag and an ASN', () {
    expect(
      Statistics.fromJson({
        'documents_total': 2,
        'documents_inbox': null,
        'inbox_tags': null,
        'document_file_type_counts': <Object?>[],
        'character_count': null,
        'current_asn': 0,
      }),
      const Statistics(documentsTotal: 2),
    );
  });

  test('an answer that is not one is null', () {
    expect(Statistics.fromJson({'detail': 'x'}), isNull);
    expect(Statistics.fromJson(null), isNull);
  });

  test('a user who may not see them has none, and none are kept', () async {
    await repository.fetch();
    http.answer = (_) => answer(403, '{"detail":"No."}');
    expect(await repository.fetch(), isNull);
    expect(await repository.cached(), isNull);
  });

  test('a failure keeps what there is', () async {
    await repository.fetch();
    http.answer = (_) => answer(500, '{}');
    await expectLater(repository.fetch(), throwsA(isA<ServerErrorException>()));
    expect(await repository.cached(), _expected);
  });
}
