import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

part 'tag_dto.g.dart';

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class TagDto {
  const TagDto({
    required this.id,
    required this.name,
    required this.color,
    required this.documentCount,
  });

  factory TagDto.fromJson(Map<String, Object?> json) => _$TagDtoFromJson(json);

  /// The names in JSON.
  static Iterable<String> get fields => _$TagDtoFieldMap.values;

  final int id;
  final String name;

  /// Such as `#a6cee3`.
  final String? color;

  @JsonKey(name: 'document_count')
  final int documentCount;

  DocumentTag toEntity() => DocumentTag(
    id: id,
    name: name,
    color: DocumentTag.parseColor(color),
    documentCount: documentCount,
  );
}
