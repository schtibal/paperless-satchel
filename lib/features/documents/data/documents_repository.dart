import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/features/documents/data/document_summary_dto.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

/// The documents of an account.
class DocumentsRepository {
  const DocumentsRepository(this._client);

  final ApiClient _client;

  /// A page of the list, counted from 1.
  Future<ResultPage<DocumentSummary>> page(
    int number, {
    int pageSize = 50,
    Future<void>? cancel,
  }) async {
    final page = await _client.getPage(
      'documents/',
      page: number,
      pageSize: pageSize,
      item: DocumentSummaryDto.fromJson,
      // Otherwise the list has the text of every document.
      query: {'fields': DocumentSummaryDto.fields.join(',')},
      cancel: cancel,
    );
    return page.map((dto) => dto.toEntity());
  }
}
