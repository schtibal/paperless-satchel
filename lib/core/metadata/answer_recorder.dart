import 'dart:async';

import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/metadata/record_columns.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';

/// Requests the records of [path] with [ids], so that they are recorded too.
typedef RequestIds = Future<void> Function(String path, List<int> ids);

/// How many IDs a request for related records has at most.
const _batchSize = 100;

/// The order of the document browser. A page of all documents in it proves
/// which are gone.
const documentsOrder = '-added,-id';

/// A list or one record of what is recorded.
final _address = RegExp(
  r'^(documents|correspondents|tags|document_types)/(?:(\d+)/)?$',
);

/// What else a request may have whose answer shows what is gone.
const _pageKeys = {'page', 'page_size', 'fields', 'ordering'};

/// Saves the documents, correspondents, tags and document types that answers
/// hold, in the database of one account, and removes those that they prove
/// gone. The only one that writes these tables.
class AnswerRecorder {
  AnswerRecorder(this._database, {this._request});

  final Future<AccountDatabase> _database;
  final RequestIds? _request;

  /// The related records that have been requested, by path.
  final _asked = <String, Set<int>>{};
  final _pending = <Future<void>>{};

  /// Saves what [answer] holds. Throws if the database fails.
  Future<void> record(ApiAnswer answer) async {
    final match = _address.firstMatch(answer.path);
    if (match == null) return;
    final kind = match.group(1)!;
    final single = int.tryParse(match.group(2) ?? '');
    final database = await _database;
    final sent = answer.sent.microsecondsSinceEpoch;
    final json = answer.json;

    if (json == null) {
      if (single != null) await _remove(database, kind, sent, 'id = $single');
      return;
    }
    final List<JsonObject> records;
    if (single != null) {
      records = [json];
    } else if (json['results'] case final List<Object?> results) {
      records = results.whereType<JsonObject>().toList();
    } else {
      return;
    }

    await database.transaction(() async {
      await _save(database, kind, records, sent);
      if (single == null) {
        await _removeMissing(database, kind, answer, json, records, sent);
      }
    });
    if (kind == 'documents') _track(_requestRelated(database, records));
  }

  /// Completes when the related records that were requested have arrived.
  Future<void> get idle async {
    while (_pending.isNotEmpty) {
      await Future.wait(_pending.toList());
    }
  }

  void _track(Future<void> work) {
    final done = work.catchError((Object _) {
      // They are requested again in the next session.
    });
    _pending.add(done);
    unawaited(done.whenComplete(() => _pending.remove(done)));
  }

  static Future<void> _save(
    AccountDatabase database,
    String kind,
    List<JsonObject> records,
    int sent,
  ) async {
    final byId = {for (final json in records) ?recordId(json): json};
    if (byId.isEmpty) return;
    final isDocument = kind == 'documents';
    final existing = await database
        .customSelect(
          'SELECT id, retrieved${isDocument ? ', modified' : ''} '
          'FROM "$kind" WHERE id IN (${byId.keys.join(',')})',
        )
        .get();
    final saved = {for (final row in existing) row.read<int>('id'): row};

    final rows = <int, UpdateCompanion<Object?>>{};
    for (final MapEntry(key: id, value: json) in byId.entries) {
      if (saved[id] case final row?) {
        if (row.read<int>('retrieved') > sent) continue;
        final before = isDocument ? row.read<int?>('modified') : null;
        final after = recordMoment(json, 'modified');
        if (before != null && after != null && after < before) continue;
      }
      final UpdateCompanion<Object?>? columns = switch (kind) {
        'documents' => documentColumns(json, id, sent),
        'correspondents' => correspondentColumns(json, id, sent),
        'tags' => tagColumns(json, id, sent),
        _ => documentTypeColumns(json, id, sent),
      };
      if (columns == null) continue;
      if (saved.containsKey(id) || isComplete(columns)) rows[id] = columns;
    }

    final table = _table(database, kind);
    await database.batch((batch) {
      for (final MapEntry(key: id, value: columns) in rows.entries) {
        if (saved.containsKey(id)) {
          batch.update(
            table,
            columns,
            where: (_) => CustomExpression<bool>('"id" = $id'),
          );
        } else {
          batch.insert(table, columns);
        }
      }
    });
  }

  static TableInfo<Table, Object?> _table(
    AccountDatabase database,
    String kind,
  ) => switch (kind) {
    'documents' => database.savedDocuments,
    'correspondents' => database.correspondents,
    'tags' => database.knownTags,
    _ => database.documentTypes,
  };

  /// Removes what a list proves gone: those of `id__in` that it left out, and
  /// for a page of all documents, those between its first and last.
  static Future<void> _removeMissing(
    AccountDatabase database,
    String kind,
    ApiAnswer answer,
    JsonObject json,
    List<JsonObject> records,
    int sent,
  ) async {
    final query = answer.query;
    final ids = [for (final json in records) recordId(json)];
    if (ids.contains(null) || ids.length != records.length) return;
    final page = int.tryParse(query['page'] ?? '1');
    final last = json['next'] == null;
    final others = query.keys.toSet().difference({..._pageKeys, 'id__in'});
    if (others.isNotEmpty || page == null) return;

    if (query['id__in'] case final asked?) {
      if (!last || page != 1) return;
      final gone = asked
          .split(',')
          .map(int.tryParse)
          .nonNulls
          .toSet()
          .difference(ids.toSet());
      if (gone.isEmpty) return;
      return _remove(database, kind, sent, 'id IN (${gone.join(',')})');
    }

    if (kind != 'documents' || query['ordering'] != documentsOrder) return;
    final first = page == 1;
    final notOnPage = ids.isEmpty ? '' : ' AND id NOT IN (${ids.join(',')})';
    if (first && last) return _remove(database, kind, sent, '1$notOnPage');
    final added = [for (final json in records) recordMoment(json, 'added')];
    if (records.isEmpty || added.contains(null)) return;
    final conditions = [
      'added IS NOT NULL',
      if (!first)
        '(added < ${added.first} OR '
            '(added = ${added.first} AND id <= ${ids.first}))',
      if (!last)
        '(added > ${added.last} OR '
            '(added = ${added.last} AND id >= ${ids.last}))',
    ];
    await _remove(
      database,
      kind,
      sent,
      '${conditions.join(' AND ')}$notOnPage',
    );
  }

  /// Removes the rows that match [where] and were saved before [sent].
  static Future<void> _remove(
    AccountDatabase database,
    String kind,
    int sent,
    String where,
  ) => database.customStatement(
    'DELETE FROM "$kind" WHERE retrieved < $sent AND $where',
  );

  /// Requests the correspondents, tags and document types of [documents] that
  /// are neither saved nor requested before.
  Future<void> _requestRelated(
    AccountDatabase database,
    List<JsonObject> documents,
  ) async {
    final request = _request;
    if (request == null) return;
    final needed = {
      'correspondents': {
        for (final json in documents) ...recordIds(json, 'correspondent'),
      },
      'document_types': {
        for (final json in documents) ...recordIds(json, 'document_type'),
      },
      'tags': {for (final json in documents) ...recordIds(json, 'tags')},
    };
    for (final MapEntry(key: kind, value: ids) in needed.entries) {
      final asked = _asked.putIfAbsent(kind, () => {});
      ids.removeAll(asked);
      if (ids.isEmpty) continue;
      final saved = await database
          .customSelect('SELECT id FROM "$kind" WHERE id IN (${ids.join(',')})')
          .get();
      ids.removeAll(saved.map((row) => row.read<int>('id')));
      // Another answer may have asked meanwhile.
      ids.removeAll(asked);
      asked.addAll(ids);
      final missing = ids.toList()..sort();
      for (var start = 0; start < missing.length; start += _batchSize) {
        _track(
          request('$kind/', missing.skip(start).take(_batchSize).toList()),
        );
      }
    }
  }
}
