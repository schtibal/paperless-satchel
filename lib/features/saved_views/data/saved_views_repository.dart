import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_view_dto.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';

const _pageSize = 100;

/// `settings.saved_views` of the user settings, as JSON.
const _settingsName = 'saved_view_settings';

/// The user and permissions of the user settings, as JSON.
const _userName = 'server_user';

/// What the device has of the saved views of an account.
class CachedViews extends Equatable {
  const CachedViews({
    this.views = const [],
    this.counts = const {},
    this.settings,
    this.user = const ServerUser(),
  });

  /// In the order of the server.
  final List<SavedView> views;

  /// How many documents each view had when it was last counted, by ID.
  final Map<int, int> counts;

  /// Null if they were never retrieved.
  final ViewSettings? settings;

  /// Who is logged in, as far as that is known.
  final ServerUser user;

  @override
  List<Object?> get props => [views, counts, settings, user];

  // Names and rules are personal.
  @override
  bool get stringify => false;
}

/// The saved views of an account, and what its user chose about them.
class SavedViewsRepository {
  SavedViewsRepository({required this._client, required this._database});

  final ApiClient _client;
  final AccountDatabase _database;

  Future<CachedViews> cached() async {
    final table = _database.savedViews;
    final rows = await (_database.select(
      table,
    )..orderBy([(row) => OrderingTerm.asc(row.position)])).get();
    final views = <SavedView>[];
    final counts = <int, int>{};
    for (final row in rows) {
      final view = _read(row.definition);
      // One that a newer app saved may not be readable.
      if (view == null) continue;
      views.add(view);
      if (row.documentCount case final count?) counts[row.id] = count;
    }
    final settings = await _database.setting(_settingsName);
    final user = await _database.setting(_userName);
    return CachedViews(
      user: user == null
          ? const ServerUser()
          : ServerUser.fromJson(_decode(user)),
      views: views,
      counts: counts,
      settings: settings == null
          ? null
          : ViewSettings.fromJson(_decode(settings)),
    );
  }

  static Object? _decode(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  static SavedView? _read(String definition) {
    try {
      return switch (_decode(definition)) {
        final Map<String, Object?> json => SavedViewDto.fromJson(
          json,
        ).toEntity(),
        _ => null,
      };
    } on CheckedFromJsonException {
      return null;
    }
  }

  /// Retrieves all views, in the order of the server, and keeps them in place
  /// of those before. A view whose rules or sort changed loses its count and
  /// documents. A user who may not see saved views has none.
  Future<List<SavedView>> fetchViews({Future<void>? cancel}) async {
    final sent = DateTime.now().microsecondsSinceEpoch;
    final List<(SavedView, JsonObject)> all;
    try {
      all = await _fetchAll(cancel);
    } on NoPermissionException {
      await _database.delete(_database.savedViews).go();
      return const [];
    }
    await _database.transaction(() async {
      final before = {
        for (final row in await _database.select(_database.savedViews).get())
          row.id: row,
      };
      final table = _database.savedViews;
      await (_database.delete(table)..where(
            (row) => row.id.isNotIn([for (final (view, _) in all) view.id]),
          ))
          .go();
      for (final (position, (view, json)) in all.indexed) {
        final old = before[view.id];
        final same = old != null && _sameDocuments(_read(old.definition), view);
        await _database
            .into(table)
            .insertOnConflictUpdate(
              SavedViewsCompanion.insert(
                id: Value(view.id),
                position: position,
                definition: jsonEncode(json),
                documentCount: Value(same ? old.documentCount : null),
                documents: Value(same ? old.documents : null),
                retrieved: sent,
              ),
            );
      }
    });
    return [for (final (view, _) in all) view];
  }

  /// Whether [before] has the same documents in the same order as [after].
  static bool _sameDocuments(SavedView? before, SavedView after) =>
      before != null && _documentsOf(before) == _documentsOf(after);

  /// What decides which documents a view has, and their order.
  static SavedView _documentsOf(SavedView view) => SavedView(
    id: view.id,
    name: '',
    filterRules: view.filterRules,
    sortField: view.sortField,
    sortReverse: view.sortReverse,
  );

  Future<List<(SavedView, JsonObject)>> _fetchAll(Future<void>? cancel) async {
    final all = <(SavedView, JsonObject)>[];
    for (var number = 1; ; number++) {
      final page = ResultPage.fromJson(
        await _client.get(
          'saved_views/',
          query: {
            'ordering': 'name',
            'page': '$number',
            'page_size': '$_pageSize',
          },
          cancel: cancel,
        ),
        (json) => (SavedViewDto.fromJson(json).toEntity(), json),
      );
      all.addAll(page.items);
      if (!page.hasNext) return all;
    }
  }

  /// Retrieves and keeps what the user chose about their views, and who the
  /// user is.
  Future<(ViewSettings, ServerUser)> fetchSettings({
    Future<void>? cancel,
  }) async {
    final json = await _client.get('ui_settings/', cancel: cancel);
    final views = switch (json['settings']) {
      {'saved_views': final Object? views} => views,
      _ => null,
    };
    final user = {'user': json['user'], 'permissions': json['permissions']};
    await _database.setSetting(_settingsName, jsonEncode(views));
    await _database.setSetting(_userName, jsonEncode(user));
    return (ViewSettings.fromJson(views), ServerUser.fromJson(user));
  }

  /// Counts the documents of [view], and keeps the number. Throws
  /// [UnknownFilterRuleException] for a view with rules that the app does not
  /// know.
  Future<int> fetchCount(SavedView view, {Future<void>? cancel}) async {
    final parameters = filterParameters(view.filterRules);
    final page = await _client.getPage(
      'documents/',
      page: 1,
      pageSize: 1,
      item: (json) => json,
      query: {...parameters, 'fields': 'id'},
      cancel: cancel,
    );
    await (_database.update(_database.savedViews)
          ..where((row) => row.id.equals(view.id)))
        .write(SavedViewsCompanion(documentCount: Value(page.count)));
    return page.count;
  }
}
