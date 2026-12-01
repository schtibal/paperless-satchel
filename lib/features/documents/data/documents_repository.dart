import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/features/documents/data/document_summary_dto.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

/// The documents of an account.
class DocumentsRepository {
  const DocumentsRepository(this._client);

  final ApiClient _client;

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
        'ordering': '-added,-id',
        if (correspondentId != null) 'correspondent__id': '$correspondentId',
        if (tagId != null) 'tags__id__all': '$tagId',
        'text': ?text,
      },
      cancel: cancel,
    );
    return page.map((dto) => dto.toEntity());
  }
}
