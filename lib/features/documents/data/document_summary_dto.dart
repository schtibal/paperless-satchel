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
    this.storagePath,
    this.owner,
    this.shared,
    this.asn,
    this.pageCount,
    this.notes,
    this.customFields,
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

  /// The ID.
  @JsonKey(name: 'storage_path')
  final int? storagePath;

  /// The ID of the user.
  final int? owner;

  @JsonKey(name: 'is_shared_by_requester')
  final bool? shared;

  @JsonKey(name: 'archive_serial_number')
  final int? asn;

  @JsonKey(name: 'page_count')
  final int? pageCount;

  /// Only their number is used.
  final List<Object?>? notes;

  /// Objects with `field` and `value`. Others are ignored.
  @JsonKey(name: 'custom_fields')
  final List<Object?>? customFields;

  DocumentSummary toEntity() => DocumentSummary(
    id: id,
    title: title,
    created: created,
    modified: modified.toUtc(),
    added: added.toUtc(),
    correspondentId: correspondent,
    documentTypeId: documentType,
    tagIds: tags,
    storagePathId: storagePath,
    ownerId: owner,
    shared: shared,
    asn: asn,
    pageCount: pageCount,
    noteCount: notes?.length,
    customFields: customFieldValues(customFields),
  );
}

/// The values in [json], the custom fields of a document as the server gives
/// them. What is not understood is left out.
List<CustomFieldValue> customFieldValues(Object? json) => [
  if (json is List<Object?>)
    for (final item in json)
      if (item case {'field': final int field})
        CustomFieldValue(field, (item as Map<String, Object?>)['value']),
];
