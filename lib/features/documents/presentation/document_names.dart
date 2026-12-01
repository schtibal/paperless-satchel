import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

/// What is known of the names behind the IDs of documents.
class DocumentNames extends Equatable {
  const DocumentNames({this.correspondents = const {}, this.tags = const {}});

  /// By ID. One that is on the way is not there. Null for none to show.
  final Map<int, String?> correspondents;

  /// By ID. One that is on the way is not there. Null for none to show.
  final Map<int, DocumentTag?> tags;

  /// Empty while it is on the way. Null if there is none to show.
  String? correspondentOf(DocumentSummary document) {
    final id = document.correspondentId;
    if (id == null) return null;
    return correspondents.containsKey(id) ? correspondents[id] : '';
  }

  /// By name, without those on the way. Null if there are none to show.
  List<DocumentTag>? tagsOf(DocumentSummary document) {
    if (!hasTags(document)) return null;
    return [for (final id in document.tagIds) ?tags[id]]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Whether there are some to show, or on the way.
  bool hasTags(DocumentSummary document) =>
      document.tagIds.any((id) => tags[id] != null || !tags.containsKey(id));

  @override
  List<Object?> get props => [correspondents, tags];

  // Names stay out of logs.
  @override
  bool get stringify => false;
}
