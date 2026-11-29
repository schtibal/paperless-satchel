@Tags(['contract'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../tools/src/paperless_api.dart';
import '../tools/src/seed_data.dart';
import 'support/server.dart';

void main() {
  Future<ApiResponse> list(Map<String, String> query) async =>
      expectStatus(await readerApi.get('documents/', query), 200);

  Future<Map<String, Object?>> titled(String title) async =>
      (await list({'title__iexact': title})).results.single;

  Iterable<Object?> titles(ApiResponse response) =>
      response.results.map((document) => document['title']);

  group('the list', () {
    test('has pages that link to each other', () async {
      final first = await list({'page_size': '5'});
      final last = await list({'page_size': '5', 'page': '3'});

      expect(first.object['count'], readerDocumentCount);
      expect(first.object['previous'], isNull);
      expect(first.object['next'], contains('page=2'));
      expect(last.results, hasLength(2));
      expect(last.object['next'], isNull);
    });

    test('answers 404 after the last page', () async {
      final response = await readerApi.get('documents/', {'page': '99'});

      expect(response.status, 404);
    });

    test('can be in order of creation', () async {
      expect(
        titles(await list({'ordering': 'created'})).first,
        'Oldest document',
      );
    });

    test('keeps titles in other scripts', () async {
      expect(
        titles(await list({'page_size': '100'})),
        containsAll(['領収書 2026年3月', 'رسالة من المدرسة', 'Café receipt']),
      );
    });

    test('leaves out the trash', () async {
      expect(
        titles(await list({'page_size': '100'})),
        isNot(contains('In the trash')),
      );
    });

    test('can be filtered by a tag', () async {
      final tags = expectStatus(await readerApi.get('tags/'), 200).results;
      final finance = tags.firstWhere((tag) => tag['name'] == 'Finance');

      expect(
        titles(await list({'tags__id__all': '${finance['id']}'})),
        unorderedEquals([
          'Electricity bill January',
          'Electricity bill February',
        ]),
      );
    });

    test('can be searched by content', () async {
      expect(titles(await list({'query': 'brûlée'})), ['Café receipt']);
    });
  });

  test('a document has its details', () async {
    final document = await titled('Electricity bill January');

    expect(document['created'], '2026-01-15');
    expect(document['archive_serial_number'], 1001);
    expect(document['page_count'], 1);
    expect(document['mime_type'], 'application/pdf');
    expect(document['correspondent'], isA<int>());
    expect(document['tags'], hasLength(2));
    expect(document['custom_fields'], hasLength(3));
    expect(document['notes'], hasLength(1));
  });

  group('files:', () {
    Future<ApiResponse> file(String title, String kind) async {
      final document = await titled(title);
      return expectStatus(
        await readerApi.get('documents/${document['id']}/$kind/'),
        200,
      );
    }

    test('thumbnails are WebP', () async {
      final response = await file('Electricity bill January', 'thumb');

      expect(response.headers.contentType!.mimeType, 'image/webp');
      expect(latin1.decode(response.bytes.sublist(8, 12)), 'WEBP');
    });

    test('previews are PDFs, shown in place', () async {
      final response = await file('Electricity contract', 'preview');

      expect(response.headers.contentType!.mimeType, 'application/pdf');
      expect(
        response.headers.value('content-disposition'),
        startsWith('inline'),
      );
      expect(latin1.decode(response.bytes.sublist(0, 5)), '%PDF-');
    });

    test('downloads are attachments', () async {
      final response = await file('Electricity contract', 'download');

      expect(
        response.headers.value('content-disposition'),
        startsWith('attachment'),
      );
    });

    test('text documents keep their type', () async {
      final response = await file('Plain text note', 'download');

      expect(response.headers.contentType!.mimeType, 'text/plain');
      expect(response.text, startsWith('A plain text document.'));
    });
  });
}
