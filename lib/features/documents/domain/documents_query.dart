import 'package:equatable/equatable.dart';

/// Which documents a list shows. What is null does not matter.
class DocumentsQuery extends Equatable {
  const DocumentsQuery(
    this.accountId, {
    this.correspondentId,
    this.tagId,
    this.text,
    this.viewId,
  });

  final String accountId;

  /// Only documents of this correspondent.
  final int? correspondentId;

  /// Only documents with this tag.
  final int? tagId;

  /// Only documents with this in their title or content.
  final String? text;

  /// The documents of this saved view, with its rules and order. Alone.
  final int? viewId;

  /// Whether it leaves documents out.
  bool get isFiltered =>
      correspondentId != null ||
      tagId != null ||
      text != null ||
      viewId != null;

  DocumentsQuery copyWith({
    String? accountId,
    int? correspondentId,
    int? tagId,
    String? text,
    int? viewId,
  }) => DocumentsQuery(
    accountId ?? this.accountId,
    correspondentId: correspondentId ?? this.correspondentId,
    tagId: tagId ?? this.tagId,
    text: text ?? this.text,
    viewId: viewId ?? this.viewId,
  );

  @override
  List<Object?> get props => [accountId, correspondentId, tagId, text, viewId];

  // What is searched for stays out of logs.
  @override
  bool get stringify => false;
}
