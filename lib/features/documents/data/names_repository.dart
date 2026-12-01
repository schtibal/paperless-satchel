import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/features/documents/data/correspondent_dto.dart';
import 'package:paperless_satchel/features/documents/data/tag_dto.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

/// How many IDs a request has at most, to keep its address short.
const _batchSize = 100;

/// The names behind the IDs that documents have.
class NamesRepository {
  const NamesRepository(this._client);

  final ApiClient _client;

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
