import 'package:equatable/equatable.dart';

/// What a list shows of a document.
class DocumentSummary extends Equatable {
  const DocumentSummary({
    required this.id,
    required this.title,
    required this.created,
    required this.modified,
    required this.added,
    this.correspondentId,
    this.documentTypeId,
    this.tagIds = const [],
  });

  final int id;
  final String title;

  /// A date without a time.
  final DateTime created;

  /// When the server last changed it, in UTC.
  final DateTime modified;

  /// When it was added to the server, in UTC. The browser's order is by it.
  final DateTime added;

  final int? correspondentId;
  final int? documentTypeId;
  final List<int> tagIds;

  /// Whether it comes before [other] in the browser: added later, or at the
  /// same time with a higher ID.
  bool isBefore(DocumentSummary other) =>
      added.isAfter(other.added) ||
      (added.isAtSameMomentAs(other.added) && id > other.id);

  DocumentSummary copyWith({
    int? id,
    String? title,
    DateTime? created,
    DateTime? modified,
    DateTime? added,
    int? correspondentId,
    int? documentTypeId,
    List<int>? tagIds,
  }) {
    return DocumentSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      created: created ?? this.created,
      modified: modified ?? this.modified,
      added: added ?? this.added,
      correspondentId: correspondentId ?? this.correspondentId,
      documentTypeId: documentTypeId ?? this.documentTypeId,
      tagIds: tagIds ?? this.tagIds,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    created,
    modified,
    added,
    correspondentId,
    documentTypeId,
    tagIds,
  ];

  // Titles stay out of logs.
  @override
  bool get stringify => false;
}
