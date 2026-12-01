import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/correspondent_dto.dart';
import 'package:paperless_satchel/features/documents/data/tag_dto.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

/// How many IDs a request has at most, to keep its address short.
const _batchSize = 100;

/// The names behind the IDs that documents have.
class NamesRepository {
  const NamesRepository(this._client, {this._database});

  final ApiClient _client;

  /// Without it, names only come from the server.
  final AccountDatabase? _database;

  /// The correspondents with [ids]: those on the device first, if all are there,
  /// and then those from the server. If that fails, those on the device stay.
  Stream<Map<int, String>> savedThenNew(
    Set<int> ids, {
    Future<void>? cancel,
  }) async* {
    final saved = await _saved(ids);
    final all = saved.length == ids.length;
    if (all && ids.isNotEmpty) yield saved;
    final Map<int, String> found;
    try {
      found = await correspondents(ids, cancel: cancel);
    } on ApiException {
      if (saved.isEmpty) rethrow;
      if (!all) yield saved;
      return;
    }
    yield found;
  }

  /// The name of a correspondent, from the device if it is there. Null if the
  /// user may not see it.
  Future<String?> correspondent(int id, {Future<void>? cancel}) async =>
      (await _saved({id}))[id] ??
      (await correspondents({id}, cancel: cancel))[id];

  /// The name of a tag, in the same way.
  Future<String?> tag(int id, {Future<void>? cancel}) async =>
      await _savedTag(id) ?? (await tags({id}, cancel: cancel))[id]?.name;

  Future<String?> _savedTag(int id) async {
    final database = _database;
    if (database == null) return null;
    try {
      final query = database.select(database.knownTags)
        ..where((row) => row.id.equals(id));
      return (await query.getSingleOrNull())?.name;
    } on Object {
      // The server has it too.
      return null;
    }
  }

  Future<Map<int, String>> _saved(Set<int> ids) async {
    final database = _database;
    if (database == null) return const {};
    try {
      final rows = await (database.select(
        database.correspondents,
      )..where((row) => row.id.isIn(ids))).get();
      return {for (final row in rows) row.id: row.name};
    } on Object {
      // The server has them too.
      return const {};
    }
  }

  /// The correspondents with [ids], without those that the user may not see.
  Future<Map<int, String>> correspondents(
    Set<int> ids, {
    Future<void>? cancel,
  }) async {
    final items = await _withIds(
      'correspondents/',
      ids,
      CorrespondentDto.fromJson,
      cancel,
    );
    return {for (final item in items) item.id: item.name};
  }

  /// The tags with [ids], without those that the user may not see.
  Future<Map<int, DocumentTag>> tags(
    Set<int> ids, {
    Future<void>? cancel,
  }) async {
    final items = await _withIds('tags/', ids, TagDto.fromJson, cancel);
    return {for (final item in items) item.id: item.toEntity()};
  }

  // Without IDs there is no request, because it would be answered with all.
  Future<List<T>> _withIds<T>(
    String path,
    Set<int> ids,
    T Function(JsonObject json) item,
    Future<void>? cancel,
  ) async {
    final all = ids.toList();
    final items = <T>[];
    for (var start = 0; start < all.length; start += _batchSize) {
      final page = await _client.getPage(
        path,
        page: 1,
        pageSize: _batchSize,
        item: item,
        query: {'id__in': all.skip(start).take(_batchSize).join(',')},
        cancel: cancel,
      );
      items.addAll(page.items);
    }
    return items;
  }
}
