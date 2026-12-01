import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/network/whole_list.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/data/tag_dto.dart';

const _pageSize = 250;

const _completeSetting = 'tags_complete';

/// The tags of an account.
class TagsRepository {
  TagsRepository({required this._client, required this._database});

  final ApiClient _client;
  final AccountDatabase _database;

  Future<CachedList<DocumentTag>> cached() async {
    final rows = await _database.select(_database.knownTags).get();
    return CachedList(
      items: [
        for (final row in rows)
          DocumentTag(
            id: row.id,
            name: row.name,
            color: row.color,
            documentCount: row.documentCount,
          ),
      ],
      complete: await _database.setting(_completeSetting) != null,
    );
  }

  /// Retrieves all. What arrives is saved first. An update without
  /// [ListUpdate.all] is the last one if the list changed too much in the
  /// meantime.
  Stream<ListUpdate<DocumentTag>> fetch({Future<void>? cancel}) async* {
    await for (final update in readWholeList(
      page: (number) => _page(number, cancel),
      idOf: (tag) => tag.id,
    )) {
      await _save(update.arrived);
      if (update.all case final all?) await _finish(all);
      yield update;
      if (update.all != null) return;
    }
    await _database.setSetting(_completeSetting, null);
  }

  Future<ResultPage<DocumentTag>> _page(
    int number,
    Future<void>? cancel,
  ) async {
    final page = await _client.getPage(
      'tags/',
      page: number,
      pageSize: _pageSize,
      item: TagDto.fromJson,
      query: {'ordering': 'name'},
      cancel: cancel,
    );
    return page.map((dto) => dto.toEntity());
  }

  Future<void> _save(List<DocumentTag> tags) => _database.batch(
    (batch) => batch.insertAllOnConflictUpdate(_database.knownTags, [
      for (final tag in tags)
        KnownTagsCompanion.insert(
          id: Value(tag.id),
          name: tag.name,
          color: Value(tag.color),
          documentCount: Value(tag.documentCount),
        ),
    ]),
  );

  /// Deletes those that are not in [all], the whole list.
  Future<void> _finish(Set<int> all) => _database.transaction(() async {
    final rows = await _database.select(_database.knownTags).get();
    for (final row in rows) {
      if (all.contains(row.id)) continue;
      await (_database.delete(
        _database.knownTags,
      )..where((table) => table.id.equals(row.id))).go();
    }
    await _database.setSetting(_completeSetting, 'true');
  });
}
