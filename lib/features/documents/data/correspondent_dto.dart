import 'package:json_annotation/json_annotation.dart';

part 'correspondent_dto.g.dart';

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class CorrespondentDto {
  const CorrespondentDto({required this.id, required this.name});

  factory CorrespondentDto.fromJson(Map<String, Object?> json) =>
      _$CorrespondentDtoFromJson(json);

  /// The names in JSON.
  static Iterable<String> get fields => _$CorrespondentDtoFieldMap.values;

  final int id;
  final String name;
}
