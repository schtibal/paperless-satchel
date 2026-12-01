import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';

/// The addresses of the pages of a list of documents.
extension DocumentsPaths on DocumentsQuery {
  /// The list itself.
  String get path => switch (correspondentId) {
    final id? => AppPaths.correspondent(accountId, id),
    null => AppPaths.home(accountId),
  };

  /// A document, opened from the list.
  String document(int documentId) => switch (correspondentId) {
    final id? => AppPaths.correspondentDocument(accountId, id, documentId),
    null => AppPaths.document(accountId, documentId),
  };
}
