import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/document_summary_dto.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/merge_page.dart';

/// The parameters and order of a saved view.
typedef ViewFilter = ({Map<String, String> parameters, String? ordering});

/// The documents of an account.
class DocumentsRepository {
  const DocumentsRepository(this._client, {this._database});

  final ApiClient _client;

  /// Without it, nothing is saved.
  final AccountDatabase? _database;

  /// The saved documents that [query] asks for, in the order of the server.
  /// None for a search. None if the database fails.
  Future<List<DocumentSummary>> saved(DocumentsQuery query) async {
    final database = _database;
    if (database == null || query.text != null) return const [];
    if (query.viewId case final id?) return _savedOfView(database, id);
    final table = database.savedDocuments;
    final select = database.select(table)
      ..where(
        (row) =>
            row.title.isNotNull() &
            row.created.isNotNull() &
            row.added.isNotNull() &
            row.modified.isNotNull() &
            row.tags.isNotNull(),
      )
      ..orderBy([
        (row) => OrderingTerm.desc(row.added),
        (row) => OrderingTerm.desc(row.id),
      ]);
    if (query.correspondentId case final id?) {
      select.where((row) => row.correspondent.equals(id));
    }
    if (query.tagId case final id?) {
      select.where((row) => row.tags.like('%,$id,%'));
    }
    try {
      return [for (final row in await select.get()) _summary(row)];
    } on Object {
      // The server has them too.
      return const [];
    }
  }

  /// Those that were retrieved of the view with [viewId], in its order.
  Future<List<DocumentSummary>> _savedOfView(
    AccountDatabase database,
    int viewId,
  ) async {
    try {
      final ids = _idsIn(await _keptOf(database, viewId));
      if (ids.isEmpty) return const [];
      final rows =
          await (database.select(database.savedDocuments)..where(
                (row) =>
                    row.id.isIn(ids) &
                    row.title.isNotNull() &
                    row.created.isNotNull() &
                    row.added.isNotNull() &
                    row.modified.isNotNull() &
                    row.tags.isNotNull(),
              ))
              .get();
      final byId = {for (final row in rows) row.id: row};
      return [
        for (final id in ids)
          if (byId[id] case final row?) _summary(row),
      ];
    } on Object {
      // The server has them too.
      return const [];
    }
  }

  static Future<String?> _keptOf(AccountDatabase database, int viewId) async {
    final row = await (database.select(
      database.savedViews,
    )..where((row) => row.id.equals(viewId))).getSingleOrNull();
    return row?.documents;
  }

  static List<int> _idsIn(String? kept) => [
    for (final id in (kept ?? '').split(',')) ?int.tryParse(id),
  ];

  /// Keeps that the view with [viewId] has the documents with [ids] from
  /// [start], in place of those that it had there. After the [last] page, it
  /// has no more. Does nothing without a database, or if it fails.
  Future<void> keepOfView(
    int viewId,
    List<int> ids, {
    required int start,
    required bool last,
  }) async {
    final database = _database;
    if (database == null) return;
    try {
      await database.transaction(() async {
        final (kept, _) = mergeAt(
          _idsIn(await _keptOf(database, viewId)),
          ids,
          start: start,
          last: last,
          idOf: (id) => id,
        );
        await (database.update(
          database.savedViews,
        )..where((row) => row.id.equals(viewId))).write(
          SavedViewsCompanion(
            documents: Value(kept.isEmpty ? ',' : ',${kept.join(',')},'),
          ),
        );
      });
    } on Object {
      // Only the device lacks them.
    }
  }

  static DocumentSummary _summary(DocumentRow row) => DocumentSummary(
    id: row.id,
    title: row.title!,
    created: DateTime.parse(row.created!),
    modified: DateTime.fromMicrosecondsSinceEpoch(row.modified!, isUtc: true),
    added: DateTime.fromMicrosecondsSinceEpoch(row.added!, isUtc: true),
    correspondentId: row.correspondent,
    documentTypeId: row.documentType,
    tagIds: [for (final id in row.tags!.split(',')) ?int.tryParse(id)],
    storagePathId: row.storagePath,
    ownerId: row.owner,
    shared: row.shared == null ? null : row.shared == 1,
    asn: row.asn,
    pageCount: row.pageCount,
    noteCount: row.notes,
    customFields: row.customFields == null
        ? const []
        : customFieldValues(jsonDecode(row.customFields!)),
  );

  /// A page of the list, counted from 1. With [correspondentId] or [tagId], only
  /// documents that have it. With [text], only those that have it in their title
  /// or content, where diacritics and case do not matter. With [filter], those
  /// that its parameters ask for, in the [ordering] given, or that of the server
  /// if that is null.
  Future<ResultPage<DocumentSummary>> page(
    int number, {
    int pageSize = 50,
    int? correspondentId,
    int? tagId,
    String? text,
    ViewFilter? filter,
    Future<void>? cancel,
  }) async {
    final page = await _client.getPage(
      'documents/',
      page: number,
      pageSize: pageSize,
      item: DocumentSummaryDto.fromJson,
      // Otherwise the list has the text of every document.
      query: {
        'fields': DocumentSummaryDto.fields.join(','),
        // The last added first. The ID is for those added at the same time, which
        // would have no fixed order.
        'ordering': ?(filter == null ? documentsOrder : filter.ordering),
        ...?filter?.parameters,
        if (correspondentId != null) 'correspondent__id': '$correspondentId',
        if (tagId != null) 'tags__id__all': '$tagId',
        'text': ?text,
      },
      cancel: cancel,
    );
    return page.map((dto) => dto.toEntity());
  }
}
