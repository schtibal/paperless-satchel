import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

import '../../../support/fake_http_client.dart';

void main() {
  late FakeHttpClient fake;
  late DocumentsRepository repository;

  setUp(() {
    fake = FakeHttpClient();
    repository = DocumentsRepository(
      ApiClient(
        serverUrl: Uri.parse('https://docs.example.com'),
        httpClient: fake,
        token: 'token',
      ),
    );
  });

  void answerWith(String document) =>
      fake.answer = (_) =>
          answer(200, '{"count":1,"next":null,"results":[$document]}');

  test('reads a page, and asks only for what it needs', () async {
    answerWith(
      '{"id":7,"title":"Bill","created":"2026-01-15",'
      '"modified":"2026-11-30T14:04:09.798525+01:00",'
      '"correspondent":3,"tags":[5,6]}',
    );
    final page = await repository.page(2, pageSize: 25);

    expect(page.items, [
      DocumentSummary(
        id: 7,
        title: 'Bill',
        created: DateTime(2026, 1, 15),
        modified: DateTime.utc(2026, 11, 30, 13, 4, 9, 798, 525),
        correspondentId: 3,
        tagIds: const [5, 6],
      ),
    ]);
    final url = fake.requests.single.url;
    expect(url.path, '/api/documents/');
    expect(url.queryParameters['page'], '2');
    expect(url.queryParameters['page_size'], '25');
    // Documents of one day have no fixed order without the ID.
    expect(url.queryParameters['ordering'], '-created,-id');
    expect(url.queryParameters['fields']!.split(','), {
      'id',
      'title',
      'created',
      'modified',
      'correspondent',
      'tags',
    });
  });

  test('a document can be without correspondent and tags', () async {
    answerWith(
      '{"id":7,"title":"Bill","created":"2026-01-15",'
      '"modified":"2026-11-30T13:04:09Z","correspondent":null,"tags":[]}',
    );
    final document = (await repository.page(1)).items.single;
    expect(document.correspondentId, isNull);
    expect(document.tagIds, isEmpty);
  });

  for (final document in [
    '{"id":7,"title":"Bill","modified":"2026-11-30T13:04:09Z"}',
    '{"id":7,"title":"Bill","created":"2026-01-15"}',
    '{"id":7,"title":"Bill","created":"2026-01-15","modified":"soon"}',
    '{"id":7,"title":null,"created":"2026-01-15","modified":"2026-11-30T13:04:09Z"}',
    '{"id":"7","title":"Bill","created":"2026-01-15","modified":"2026-11-30T13:04:09Z"}',
    '{"id":7,"title":"Bill","created":"soon","modified":"2026-11-30T13:04:09Z"}',
    '{"id":7,"title":"Bill","created":"2026-01-15","modified":"2026-11-30T13:04:09Z","correspondent":"x","tags":[]}',
    '{"id":7,"title":"Bill","created":"2026-01-15","modified":"2026-11-30T13:04:09Z","tags":["x"]}',
  ]) {
    test('$document is an unexpected answer', () async {
      answerWith(document);
      await expectLater(
        repository.page(1),
        throwsA(isA<UnexpectedAnswerException>()),
      );
    });
  }

  test('the text of a document does not hold its title', () {
    final document = DocumentSummary(
      id: 7,
      title: 'Private',
      created: DateTime(2026),
      modified: DateTime.utc(2026),
    );
    expect('$document', isNot(contains('Private')));
    expect(document.copyWith(title: 'x').title, 'x');
    expect(document.copyWith(title: 'x').id, 7);
  });
}
