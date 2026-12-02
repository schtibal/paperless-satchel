import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/metadata/answer_recorder.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/document_summary_dto.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';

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

  static DocumentSummary _summary(DocumentRow row) => DocumentSummary(
    id: row.id,
    title: row.title!,
    created: DateTime.parse(row.created!),
    modified: DateTime.fromMicrosecondsSinceEpoch(row.modified!, isUtc: true),
    added: DateTime.fromMicrosecondsSinceEpoch(row.added!, isUtc: true),
    correspondentId: row.correspondent,
    documentTypeId: row.documentType,
    tagIds: [for (final id in row.tags!.split(',')) ?int.tryParse(id)],
  );

  /// A page of the list, counted from 1. With [correspondentId] or [tagId], only
  /// documents that have it. With [text], only those that have it in their title
  /// or content, where diacritics and case do not matter.
  Future<ResultPage<DocumentSummary>> page(
    int number, {
    int pageSize = 50,
    int? correspondentId,
    int? tagId,
    String? text,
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
        'ordering': documentsOrder,
        if (correspondentId != null) 'correspondent__id': '$correspondentId',
        if (tagId != null) 'tags__id__all': '$tagId',
        'text': ?text,
      },
      cancel: cancel,
    );
    return page.map((dto) => dto.toEntity());
  }
}
