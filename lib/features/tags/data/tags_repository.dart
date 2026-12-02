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
    // When the attempt that is read began. One that reads all again starts anew.
    var started = DateTime.now().microsecondsSinceEpoch;
    await for (final update in readWholeList(
      page: (number) {
        if (number == 1) started = DateTime.now().microsecondsSinceEpoch;
        return _page(number, cancel);
      },
      idOf: (tag) => tag.id,
    )) {
      if (update.all case final all?) await _finish(all, started);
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

  /// Deletes those that are not in [all], the whole list, unless another request
  /// saved them after the list was [started].
  Future<void> _finish(Set<int> all, int started) =>
      _database.transaction(() async {
        await (_database.delete(_database.knownTags)..where(
              (table) =>
                  table.id.isNotIn(all) &
                  table.retrieved.isSmallerThanValue(started),
            ))
            .go();
        await _database.setSetting(_completeSetting, 'true');
      });
}
