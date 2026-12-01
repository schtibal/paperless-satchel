import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/misc.dart';
import 'package:http/http.dart' show Abortable, BaseRequest, StreamedResponse;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

import 'fake_http_client.dart';

/// Answers requests for documents as the server does, in pages.
class FakeDocumentsServer {
  FakeDocumentsServer(this.documents) {
    http.answer = _answer;
  }

  final http = FakeHttpClient();

  /// What the server has, in its order. Can be changed at any time.
  List<DocumentSummary> documents;

  /// Happens before a page is answered.
  FutureOr<void> Function(int page)? before;

  /// What a page is answered instead, if anything.
  StreamedResponse? Function(int page)? instead;

  /// The pages that were asked for, in order.
  List<int> get pages => [for (final request in http.requests) _page(request)];

  /// The pages that were given up before they were answered.
  final cancelled = <int>[];

  ApiClient client(String accountId) => ApiClient(
    serverUrl: Uri.parse('https://docs.example.com/$accountId'),
    httpClient: http,
    token: 'token',
  );

  /// The client of every account.
  Override get override =>
      apiClientProvider.overrideWith((ref, id) async => client(id));

  static int _page(BaseRequest request) =>
      int.parse(request.url.queryParameters['page']!);

  /// Only titles are searched here.
  List<DocumentSummary> _matching(Map<String, String> query) => [
    for (final document in documents)
      if ((query['text'] == null ||
              document.title.toLowerCase().contains(query['text']!)) &&
          (query['tags__id__all'] == null ||
              document.tagIds.contains(int.parse(query['tags__id__all']!))) &&
          (query['correspondent__id'] == null ||
              '${document.correspondentId}' == query['correspondent__id']))
        document,
  ];

  Future<StreamedResponse> _answer(BaseRequest request) async {
    final page = _page(request);
    var answered = false;
    if (request case Abortable(:final abortTrigger?)) {
      unawaited(
        abortTrigger.whenComplete(() {
          if (!answered) cancelled.add(page);
        }),
      );
    }
    await before?.call(page);
    answered = true;
    if (instead?.call(page) case final response?) return response;

    final documents = _matching(request.url.queryParameters);
    final size = int.parse(request.url.queryParameters['page_size']!);
    final start = (page - 1) * size;
    if (start > 0 && start >= documents.length) {
      return answer(404, '{"detail":"Invalid page."}');
    }
    return answer(
      200,
      jsonEncode({
        'count': documents.length,
        'next': start + size < documents.length ? 'http://x/?page=next' : null,
        'results': [
          for (final document in documents.skip(start).take(size))
            {
              'id': document.id,
              'title': document.title,
              'created': document.created.toIso8601String().substring(0, 10),
              'modified': document.modified.toIso8601String(),
              'correspondent': document.correspondentId,
              'tags': document.tagIds,
            },
        ],
      }),
    );
  }
}

/// [count] documents, numbered from [first], of different heights in a list.
List<DocumentSummary> manyDocuments(int count, {int first = 1}) => [
  for (var id = first; id < first + count; id++)
    DocumentSummary(
      id: id,
      title: 'Document $id',
      created: DateTime(2026),
      modified: DateTime.utc(2026),
      correspondentId: id.isEven ? 3 : null,
      tagIds: id % 3 == 0 ? const [5] : const [],
    ),
];
