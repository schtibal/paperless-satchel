import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';

part 'correspondent_dto.g.dart';

@JsonSerializable(
  checked: true,
  createToJson: false,
  createFieldMap: true,
  fieldRename: FieldRename.snake,
)
class CorrespondentDto {
  const CorrespondentDto({
    required this.id,
    required this.name,
    required this.documentCount,
    required this.lastCorrespondence,
  });

  factory CorrespondentDto.fromJson(Map<String, Object?> json) =>
      _$CorrespondentDtoFromJson(json);

  /// The names in JSON.
  static Iterable<String> get fields => _$CorrespondentDtoFieldMap.values;

  final int id;
  final String name;
  final int documentCount;

  /// Null without documents, although the schema does not say so.
  final DateTime? lastCorrespondence;

  Correspondent toEntity() => Correspondent(
    id: id,
    name: name,
    documentCount: documentCount,
    lastDocument: lastCorrespondence,
  );
}
