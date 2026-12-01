import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

import 'fake_http_client.dart';

/// Answers requests for tags as the server does, in pages.
class FakeTagsServer {
  FakeTagsServer(this.tags) {
    client.answer = _answer;
  }

  final client = FakeHttpClient();

  /// What the server has. Can be changed at any time.
  List<DocumentTag> tags;

  /// Happens before the request with this number, from 1, is answered.
  FutureOr<void> Function(int request)? before;

  /// What the request with this number is answered instead, if anything.
  http.StreamedResponse? Function(int request)? instead;

  Future<http.StreamedResponse> _answer(http.BaseRequest request) async {
    final number = client.requests.length;
    await before?.call(number);
    if (instead?.call(number) case final response?) return response;

    final query = request.url.queryParameters;
    final size = int.parse(query['page_size']!);
    final start = (int.parse(query['page']!) - 1) * size;
    if (start > 0 && start >= tags.length) {
      return answer(404, '{"detail":"Invalid page."}');
    }
    return answer(
      200,
      jsonEncode({
        'count': tags.length,
        'next': start + size < tags.length ? 'http://x/?page=next' : null,
        'results': [
          for (final tag in tags.skip(start).take(size))
            {
              'id': tag.id,
              'name': tag.name,
              'color': switch (tag.color) {
                final color? =>
                  '#${(color & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
                null => 'none',
              },
              'document_count': ?tag.documentCount,
            },
        ],
      }),
    );
  }
}

/// [count] tags, named in order.
List<DocumentTag> manyTags(int count) => [
  for (var id = 1; id <= count; id++)
    DocumentTag(
      id: id,
      name: 'Tag ${'$id'.padLeft(4, '0')}',
      color: id.isEven ? 0xFF33A02C : null,
      documentCount: id % 7,
    ),
];
