import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

/// What is known of the names behind the IDs of documents.
class DocumentNames extends Equatable {
  const DocumentNames({this.correspondents, this.tags});

  /// By ID. Null while they are on the way.
  final Map<int, String>? correspondents;

  /// By ID. Null while they are on the way.
  final Map<int, DocumentTag>? tags;

  /// Empty while it is on the way. Null if there is none to show.
  String? correspondentOf(DocumentSummary document) {
    final id = document.correspondentId;
    if (id == null) return null;
    final correspondents = this.correspondents;
    return correspondents == null ? '' : correspondents[id];
  }

  /// By name. Empty while they are on the way. Null if there are none to show.
  List<DocumentTag>? tagsOf(DocumentSummary document) {
    if (document.tagIds.isEmpty) return null;
    final tags = this.tags;
    if (tags == null) return const [];
    final found = [for (final id in document.tagIds) ?tags[id]]
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return found.isEmpty ? null : found;
  }

  @override
  List<Object?> get props => [correspondents, tags];

  // Names stay out of logs.
  @override
  bool get stringify => false;
}
