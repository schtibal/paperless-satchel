import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

part 'document_summary_dto.g.dart';

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class DocumentSummaryDto {
  const DocumentSummaryDto({
    required this.id,
    required this.title,
    required this.created,
    required this.modified,
    required this.added,
    required this.correspondent,
    required this.documentType,
    required this.tags,
  });

  factory DocumentSummaryDto.fromJson(Map<String, Object?> json) =>
      _$DocumentSummaryDtoFromJson(json);

  /// The names in JSON, which are also what to ask the server for.
  static Iterable<String> get fields => _$DocumentSummaryDtoFieldMap.values;

  final int id;
  final String title;
  final DateTime created;
  final DateTime modified;
  final DateTime added;

  /// The ID.
  final int? correspondent;

  /// The ID.
  @JsonKey(name: 'document_type')
  final int? documentType;

  /// The IDs.
  final List<int> tags;

  DocumentSummary toEntity() => DocumentSummary(
    id: id,
    title: title,
    created: created,
    modified: modified.toUtc(),
    added: added.toUtc(),
    correspondentId: correspondent,
    documentTypeId: documentType,
    tagIds: tags,
  );
}
