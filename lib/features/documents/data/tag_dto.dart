import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';

part 'tag_dto.g.dart';

final _hexColor = RegExp(r'^#[0-9a-fA-F]{6}$');

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class TagDto {
  const TagDto({required this.id, required this.name, required this.color});

  factory TagDto.fromJson(Map<String, Object?> json) => _$TagDtoFromJson(json);

  /// The names in JSON.
  static Iterable<String> get fields => _$TagDtoFieldMap.values;

  final int id;
  final String name;

  /// Such as `#a6cee3`.
  final String? color;

  DocumentTag toEntity() => DocumentTag(
    id: id,
    name: name,
    color: switch (color) {
      final color? when _hexColor.hasMatch(color) =>
        0xFF000000 | int.parse(color.substring(1), radix: 16),
      _ => null,
    },
  );
}
