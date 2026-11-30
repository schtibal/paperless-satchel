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
    answerWith('{"id":7,"title":"Bill","created":"2026-01-15"}');
    final page = await repository.page(2, pageSize: 25);

    expect(page.items, [
      DocumentSummary(id: 7, title: 'Bill', created: DateTime(2026, 1, 15)),
    ]);
    final url = fake.requests.single.url;
    expect(url.path, '/api/documents/');
    expect(url.queryParameters['page'], '2');
    expect(url.queryParameters['page_size'], '25');
    expect(url.queryParameters['fields']!.split(','), {
      'id',
      'title',
      'created',
    });
  });

  for (final document in [
    '{"id":7,"title":"Bill"}',
    '{"id":7,"title":null,"created":"2026-01-15"}',
    '{"id":"7","title":"Bill","created":"2026-01-15"}',
    '{"id":7,"title":"Bill","created":"soon"}',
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
    );
    expect('$document', isNot(contains('Private')));
    expect(document.copyWith(title: 'x').title, 'x');
    expect(document.copyWith(title: 'x').id, 7);
  });
}
