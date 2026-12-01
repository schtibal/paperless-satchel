import 'package:equatable/equatable.dart';

/// Which documents a list shows. What is null does not matter.
class DocumentsQuery extends Equatable {
  const DocumentsQuery(
    this.accountId, {
    this.correspondentId,
    this.tagId,
    this.text,
  });

  final String accountId;

  /// Only documents of this correspondent.
  final int? correspondentId;

  /// Only documents with this tag.
  final int? tagId;

  /// Only documents with this in their title or content.
  final String? text;

  /// Whether it leaves documents out.
  bool get isFiltered =>
      correspondentId != null || tagId != null || text != null;

  DocumentsQuery copyWith({
    String? accountId,
    int? correspondentId,
    int? tagId,
    String? text,
  }) => DocumentsQuery(
    accountId ?? this.accountId,
    correspondentId: correspondentId ?? this.correspondentId,
    tagId: tagId ?? this.tagId,
    text: text ?? this.text,
  );

  @override
  List<Object?> get props => [accountId, correspondentId, tagId, text];

  // What is searched for stays out of logs.
  @override
  bool get stringify => false;
}
