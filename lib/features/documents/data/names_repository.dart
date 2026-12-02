import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/correspondent_dto.dart';
import 'package:paperless_satchel/features/documents/data/document_type_dto.dart';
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
  Stream<Map<int, String>> savedThenNew(Set<int> ids, {Future<void>? cancel}) =>
      _savedThenNew(
        ids,
        _savedCorrespondents(ids),
        () => correspondents(ids, cancel: cancel),
      );

  /// The tags with [ids], as the correspondents of [savedThenNew].
  Stream<Map<int, DocumentTag>> tagsSavedThenNew(
    Set<int> ids, {
    Future<void>? cancel,
  }) => _savedThenNew(ids, _savedTags(ids), () => tags(ids, cancel: cancel));

  /// The name of a correspondent, from the device if it is there. Null if the
  /// user may not see it.
  Future<String?> correspondent(int id, {Future<void>? cancel}) async =>
      (await _savedCorrespondents({id}))[id] ??
      (await correspondents({id}, cancel: cancel))[id];

  /// The name of a tag, in the same way.
  Future<String?> tag(int id, {Future<void>? cancel}) async =>
      (await _savedTags({id}))[id]?.name ??
      (await tags({id}, cancel: cancel))[id]?.name;

  /// The name of a document type, in the same way.
  Future<String?> documentType(int id, {Future<void>? cancel}) async =>
      (await _savedDocumentTypes({id}))[id] ??
      (await documentTypes({id}, cancel: cancel))[id];

  static Stream<Map<int, T>> _savedThenNew<T>(
    Set<int> ids,
    Future<Map<int, T>> savedFuture,
    Future<Map<int, T>> Function() fetch,
  ) async* {
    final saved = await savedFuture;
    final all = saved.length == ids.length;
    if (all && ids.isNotEmpty) yield saved;
    final Map<int, T> found;
    try {
      found = await fetch();
    } on ApiException {
      if (saved.isEmpty) rethrow;
      if (!all) yield saved;
      return;
    }
    yield found;
  }

  Future<Map<int, String>> _savedCorrespondents(Set<int> ids) => _read(
    (database) async => {
      for (final row in await (database.select(
        database.correspondents,
      )..where((row) => row.id.isIn(ids))).get())
        row.id: row.name,
    },
  );

  Future<Map<int, DocumentTag>> _savedTags(Set<int> ids) => _read(
    (database) async => {
      for (final row in await (database.select(
        database.knownTags,
      )..where((row) => row.id.isIn(ids))).get())
        row.id: DocumentTag(
          id: row.id,
          name: row.name,
          color: row.color,
          documentCount: row.documentCount,
        ),
    },
  );

  Future<Map<int, String>> _savedDocumentTypes(Set<int> ids) => _read(
    (database) async => {
      for (final row in await (database.select(
        database.documentTypes,
      )..where((row) => row.id.isIn(ids))).get())
        row.id: row.name,
    },
  );

  /// Empty without a database, or if it fails. The server has them too.
  Future<Map<int, T>> _read<T>(
    Future<Map<int, T>> Function(AccountDatabase database) read,
  ) async {
    final database = _database;
    if (database == null) return const {};
    try {
      return await read(database);
    } on Object {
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

  /// The document types with [ids], without those that the user may not see.
  Future<Map<int, String>> documentTypes(
    Set<int> ids, {
    Future<void>? cancel,
  }) async {
    final items = await _withIds(
      'document_types/',
      ids,
      DocumentTypeDto.fromJson,
      cancel,
    );
    return {for (final item in items) item.id: item.name};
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
