import 'package:json_annotation/json_annotation.dart';

part 'document_type_dto.g.dart';

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class DocumentTypeDto {
  const DocumentTypeDto({required this.id, required this.name});

  factory DocumentTypeDto.fromJson(Map<String, Object?> json) =>
      _$DocumentTypeDtoFromJson(json);

  /// The names in JSON.
  static Iterable<String> get fields => _$DocumentTypeDtoFieldMap.values;

  final int id;
  final String name;
}
