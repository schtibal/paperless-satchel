import 'package:flutter_test/flutter_test.dart';
import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';

import '../../support/fake_http_client.dart';

void main() {
  Object? id(Map<String, Object?> json) => json['id'];

  Map<String, Object?> page({Object? next, Object? results}) => {
    'count': 3,
    'next': next,
    'results':
        results ??
        [
          {'id': 1},
          {'id': 2},
        ],
  };

  test('has its items, and says whether there is another', () {
    final last = ResultPage.fromJson(page(), id);
    expect(last.items, [1, 2]);
    expect(last.count, 3);
    expect(last.hasNext, isFalse);

    expect(ResultPage.fromJson(page(next: 'http://x'), id).hasNext, isTrue);
  });

  test('can be converted', () {
    final converted = ResultPage.fromJson(
      page(next: 'http://x'),
      id,
    ).map((item) => '$item');
    expect(converted.items, ['1', '2']);
    expect(converted.count, 3);
    expect(converted.hasNext, isTrue);
  });

  test('other JSON is an unexpected answer', () {
    for (final json in <Map<String, Object?>>[
      {},
      {...page(), 'count': 'three'},
      {...page(), 'next': 7},
      page(results: 'none'),
      page(results: [1]),
    ]) {
      expect(
        () => ResultPage.fromJson(json, id),
        throwsA(isA<UnexpectedAnswerException>()),
      );
    }
  });

  test('an item that does not parse is an unexpected answer', () {
    expect(
      () => ResultPage.fromJson(
        page(),
        (json) => throw CheckedFromJsonException(json, 'id', 'Item', 'x'),
      ),
      throwsA(isA<UnexpectedAnswerException>()),
    );
  });

  test('is asked for by number, whatever the link says', () async {
    final fake = FakeHttpClient()
      ..answer = (_) => answer(
        200,
        '{"count":3,"next":"http://other.example/?page=9","results":[{"id":1}]}',
      );
    final client = ApiClient(
      serverUrl: Uri.parse('https://docs.example.com'),
      httpClient: fake,
      token: 'token',
    );

    for (final number in [1, 2]) {
      final result = await client.getPage(
        'tags/',
        page: number,
        pageSize: 25,
        item: id,
        query: {'ordering': 'name'},
      );
      expect(result.hasNext, isTrue);
      expect(fake.requests.last.url.host, 'docs.example.com');
      expect(fake.requests.last.url.queryParameters, {
        'ordering': 'name',
        'page': '$number',
        'page_size': '25',
      });
    }
  });
}
