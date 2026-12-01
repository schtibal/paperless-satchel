import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/network/whole_list.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/correspondents/data/correspondent_dto.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';

/// How many the rest is retrieved in at a time.
const _pageSize = 250;

const _completeSetting = 'correspondents_complete';

typedef CachedCorrespondents = CachedList<Correspondent>;

typedef CorrespondentsUpdate = ListUpdate<Correspondent>;

/// The correspondents of an account.
class CorrespondentsRepository {
  CorrespondentsRepository({required this._client, required this._database});

  final ApiClient _client;
  final AccountDatabase _database;

  Future<CachedCorrespondents> cached() async {
    final rows = await _database.select(_database.correspondents).get();
    return CachedCorrespondents(
      items: [
        for (final row in rows)
          Correspondent(
            id: row.id,
            name: row.name,
            documentCount: row.documentCount,
            lastDocument: switch (row.lastDocument) {
              final date? => DateTime.parse(date),
              null => null,
            },
          ),
      ],
      complete: await _database.setting(_completeSetting) != null,
    );
  }

  /// Retrieves the first [firstCount] in the order of [sort], then all. What
  /// arrives is saved first. An update without [CorrespondentsUpdate.all] is the
  /// last one if the list changed too much in the meantime.
  Stream<CorrespondentsUpdate> fetch({
    required int firstCount,
    required CorrespondentSort sort,
    Future<void>? cancel,
  }) async* {
    final first = await _page(
      1,
      pageSize: firstCount,
      ordering: _ordering(sort),
      cancel: cancel,
    );
    await _save(first.items);
    final firstIds = _ids(first.items);
    if (!first.hasNext && firstIds.length == first.count) {
      await _finish(firstIds);
      yield CorrespondentsUpdate(first.items, all: firstIds);
      return;
    }
    yield CorrespondentsUpdate(first.items);

    await for (final update in readWholeList(
      page: (number) => _page(
        number,
        pageSize: _pageSize,
        // The server has no fixed order for equal counts or dates.
        ordering: _ordering(const CorrespondentSort()),
        cancel: cancel,
      ),
      idOf: (item) => item.id,
    )) {
      await _save(update.arrived);
      if (update.all case final all?) await _finish(all);
      yield update;
      if (update.all != null) return;
    }
    await _database.setSetting(_completeSetting, null);
  }

  Future<ResultPage<Correspondent>> _page(
    int number, {
    required int pageSize,
    required String ordering,
    Future<void>? cancel,
  }) async {
    final page = await _client.getPage(
      'correspondents/',
      page: number,
      pageSize: pageSize,
      item: CorrespondentDto.fromJson,
      query: {
        'ordering': ordering,
        // Not only left out otherwise: ordering by it would be a server error.
        'last_correspondence': 'true',
      },
      cancel: cancel,
    );
    return page.map((dto) => dto.toEntity());
  }

  static String _ordering(CorrespondentSort sort) {
    final direction = sort.descending ? '-' : '';
    return switch (sort.key) {
      CorrespondentSortKey.name => '${direction}name',
      CorrespondentSortKey.documentCount => '${direction}document_count,name',
      CorrespondentSortKey.lastDocument =>
        '${direction}last_correspondence,name',
    };
  }

  static Set<int> _ids(List<Correspondent> items) => {
    for (final item in items) item.id,
  };

  Future<void> _save(List<Correspondent> items) => _database.batch(
    (batch) => batch.insertAllOnConflictUpdate(_database.correspondents, [
      for (final item in items)
        CorrespondentsCompanion.insert(
          id: Value(item.id),
          name: item.name,
          documentCount: item.documentCount,
          lastDocument: Value(
            item.lastDocument?.toIso8601String().substring(0, 10),
          ),
        ),
    ]),
  );

  /// Deletes those that are not in [all], the whole list.
  Future<void> _finish(Set<int> all) => _database.transaction(() async {
    final rows = await _database.select(_database.correspondents).get();
    for (final row in rows) {
      if (all.contains(row.id)) continue;
      await (_database.delete(
        _database.correspondents,
      )..where((table) => table.id.equals(row.id))).go();
    }
    await _database.setSetting(_completeSetting, 'true');
  });
}
