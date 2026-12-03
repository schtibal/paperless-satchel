import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' show BaseRequest, StreamedResponse;

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';

import 'fake_http_client.dart';

/// Answers requests for saved views, the user's settings and the number of
/// documents of a view, as the server does.
class FakeSavedViewsServer {
  FakeSavedViewsServer({
    this.views = const [],
    this.settings = const {},
    this.counts = const {},
  }) {
    http.answer = _answer;
  }

  final http = FakeHttpClient();

  /// What the server has, in its order. Can be changed at any time.
  List<SavedView> views;

  /// What `settings.saved_views` of `/api/ui_settings/` holds.
  Map<String, Object?> settings;

  /// The number of documents for each `tags__id__all`, the only rule here.
  /// Views without it have none.
  Map<String, int> counts;

  /// What a request to a path is answered instead, if anything.
  StreamedResponse? Function(String path, Map<String, String> query)? instead;

  /// Happens before a request is answered.
  FutureOr<void> Function(String path)? before;

  ApiClient client([String server = 'https://docs.example.com']) =>
      ApiClient(serverUrl: Uri.parse(server), httpClient: http, token: 'token');

  /// The paths of the API that were asked for, with their query.
  List<Uri> get requests => [
    for (final request in http.requests)
      Uri(
        path: request.url.path.split('/api/').last,
        queryParameters: request.url.queryParameters.isEmpty
            ? null
            : request.url.queryParameters,
      ),
  ];

  Future<StreamedResponse> _answer(BaseRequest request) async {
    final path = request.url.path.split('/api/').last;
    final query = request.url.queryParameters;
    await before?.call(path);
    if (instead?.call(path, query) case final response?) return response;
    return switch (path) {
      'saved_views/' => _views(query),
      'ui_settings/' => answer(
        200,
        jsonEncode({
          'user': {'id': 1, 'username': 'someone'},
          'settings': {'language': '', 'saved_views': settings},
          'permissions': ['view_savedview'],
        }),
      ),
      'documents/' => answer(
        200,
        jsonEncode({
          'count': counts[query['tags__id__all']] ?? 0,
          'next': null,
          'results': <Object?>[],
        }),
      ),
      _ => answer(404, '{"detail":"Not found."}'),
    };
  }

  StreamedResponse _views(Map<String, String> query) {
    final size = int.parse(query['page_size']!);
    final start = (int.parse(query['page']!) - 1) * size;
    if (start > 0 && start >= views.length) {
      return answer(404, '{"detail":"Invalid page."}');
    }
    return answer(
      200,
      jsonEncode({
        'count': views.length,
        'next': start + size < views.length ? 'http://x/?page=next' : null,
        'results': [
          for (final view in views.skip(start).take(size)) savedViewJson(view),
        ],
      }),
    );
  }
}

/// A saved view as the server answers it.
Map<String, Object?> savedViewJson(SavedView view) => {
  'id': view.id,
  'name': view.name,
  'icon': view.icon,
  'sort_field': view.sortField,
  'sort_reverse': view.sortReverse,
  'filter_rules': [
    for (final rule in view.filterRules)
      {'rule_type': rule.type, 'value': rule.value},
  ],
  'page_size': view.pageSize,
  'display_mode': view.displayMode,
  'display_fields': view.displayFields,
  'owner': 1,
  'permissions': {
    'view': {'users': <int>[], 'groups': <int>[]},
    'change': {'users': <int>[], 'groups': <int>[]},
  },
  'user_can_change': true,
};

/// A view with the documents of tag [tagId].
SavedView tagView(int id, String name, int tagId, {String? icon}) => SavedView(
  id: id,
  name: name,
  icon: icon,
  sortField: 'created',
  sortReverse: true,
  filterRules: [FilterRule(6, '$tagId')],
);
