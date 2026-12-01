import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';

import 'fake_http_client.dart';

/// Answers requests for correspondents as the server does: in its order, and in
/// pages.
class FakeCorrespondentsServer {
  FakeCorrespondentsServer(this.correspondents) {
    client.answer = _answer;
  }

  final client = FakeHttpClient();

  /// What the server has. Can be changed at any time.
  List<Correspondent> correspondents;

  /// Happens before the request with this number, from 1, is answered.
  FutureOr<void> Function(int request)? before;

  /// What the request with this number is answered instead, if anything.
  http.StreamedResponse? Function(int request)? instead;

  /// What each request asked for.
  List<Map<String, String>> get asked => [
    for (final request in client.requests) request.url.queryParameters,
  ];

  Future<http.StreamedResponse> _answer(http.BaseRequest request) async {
    final number = client.requests.length;
    await before?.call(number);
    if (instead?.call(number) case final response?) return response;

    final query = request.url.queryParameters;
    final ordered = _inOrder(query['ordering'] ?? 'name');
    final size = int.parse(query['page_size']!);
    final start = (int.parse(query['page']!) - 1) * size;
    if (start > 0 && start >= ordered.length) {
      return answer(404, '{"detail":"Invalid page."}');
    }
    return answer(
      200,
      jsonEncode({
        'count': ordered.length,
        'next': start + size < ordered.length ? 'http://x/?page=next' : null,
        'results': [
          for (final item in ordered.skip(start).take(size)) _json(item, query),
        ],
      }),
    );
  }

  /// Compares by bytes, and puts those without a date first, as SQLite does.
  List<Correspondent> _inOrder(String ordering) {
    final key = ordering.split(',').first;
    final descending = key.startsWith('-');
    int compare(Correspondent a, Correspondent b) =>
        switch (key.replaceFirst('-', '')) {
          'name' => a.name.compareTo(b.name),
          'document_count' => a.documentCount.compareTo(b.documentCount),
          _ => _date(a).compareTo(_date(b)),
        };
    return [...correspondents]..sort((a, b) {
      final order = compare(a, b);
      if (order == 0) return a.name.compareTo(b.name);
      return descending ? -order : order;
    });
  }

  static Map<String, Object?> _json(
    Correspondent item,
    Map<String, String> query,
  ) => {
    'id': item.id,
    'slug': 'x',
    'name': item.name,
    'document_count': item.documentCount,
    if (query['last_correspondence'] == 'true')
      'last_correspondence': item.lastDocument == null ? null : _date(item),
  };

  static String _date(Correspondent item) =>
      item.lastDocument?.toIso8601String().substring(0, 10) ?? '';
}

/// [count] correspondents, named in order.
List<Correspondent> manyCorrespondents(int count) => [
  for (var id = 1; id <= count; id++)
    Correspondent(
      id: id,
      name: 'Name ${'$id'.padLeft(4, '0')}',
      documentCount: id % 4,
      lastDocument: id % 4 == 0 ? null : DateTime(2026, 1, 1 + id % 28),
    ),
];
