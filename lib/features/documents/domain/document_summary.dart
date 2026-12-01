import 'package:equatable/equatable.dart';

/// What a list shows of a document.
class DocumentSummary extends Equatable {
  const DocumentSummary({
    required this.id,
    required this.title,
    required this.created,
    required this.modified,
    this.correspondentId,
    this.tagIds = const [],
  });

  final int id;
  final String title;

  /// A date without a time.
  final DateTime created;

  /// When the server last changed it, in UTC.
  final DateTime modified;

  final int? correspondentId;
  final List<int> tagIds;

  DocumentSummary copyWith({
    int? id,
    String? title,
    DateTime? created,
    DateTime? modified,
    int? correspondentId,
    List<int>? tagIds,
  }) {
    return DocumentSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      created: created ?? this.created,
      modified: modified ?? this.modified,
      correspondentId: correspondentId ?? this.correspondentId,
      tagIds: tagIds ?? this.tagIds,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    created,
    modified,
    correspondentId,
    tagIds,
  ];

  // Titles stay out of logs.
  @override
  bool get stringify => false;
}
