import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/correspondents/data/correspondent_dto.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';

/// How many the rest is retrieved in at a time.
const _pageSize = 250;

/// How often the whole list is requested, if it changes in the meantime.
const _attempts = 2;

const _completeSetting = 'correspondents_complete';

/// What is on the device.
class CachedCorrespondents extends Equatable {
  const CachedCorrespondents({required this.items, required this.complete});

  final List<Correspondent> items;

  /// Whether the whole list has been retrieved.
  final bool complete;

  @override
  List<Object?> get props => [items, complete];

  @override
  bool get stringify => false;
}

/// What a request brought.
class CorrespondentsUpdate extends Equatable {
  const CorrespondentsUpdate(this.arrived, {this.all});

  final List<Correspondent> arrived;

  /// The IDs of all that exist, when the whole list has been retrieved.
  final Set<int>? all;

  @override
  List<Object?> get props => [arrived, all];

  @override
  bool get stringify => false;
}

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

    for (var attempt = 1; attempt <= _attempts; attempt++) {
      final all = <int>{};
      var changed = false;
      int? count;
      for (var number = 1, more = true; more; number++) {
        final ResultPage<Correspondent> page;
        try {
          page = await _page(
            number,
            pageSize: _pageSize,
            // The server has no fixed order for equal counts or dates.
            ordering: _ordering(const CorrespondentSort()),
            cancel: cancel,
          );
        } on NotFoundException {
          if (number == 1) rethrow;
          changed = true;
          break;
        }
        await _save(page.items);
        all.addAll(_ids(page.items));
        changed = changed || (count ??= page.count) != page.count;
        more = page.hasNext;
        if (!more && !changed && all.length == count) {
          await _finish(all);
          yield CorrespondentsUpdate(page.items, all: all);
          return;
        }
        yield CorrespondentsUpdate(page.items);
      }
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
