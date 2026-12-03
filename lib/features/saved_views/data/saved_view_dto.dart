import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';

part 'saved_view_dto.g.dart';

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class SavedViewDto {
  const SavedViewDto({
    required this.id,
    required this.name,
    required this.filterRules,
    this.icon,
    this.sortField,
    this.sortReverse,
    this.pageSize,
    this.displayMode,
    this.displayFields,
  });

  factory SavedViewDto.fromJson(Map<String, Object?> json) =>
      _$SavedViewDtoFromJson(json);

  /// The names in JSON.
  static Iterable<String> get fields => _$SavedViewDtoFieldMap.values;

  final int id;
  final String name;
  final String? icon;

  @JsonKey(name: 'sort_field')
  final String? sortField;

  @JsonKey(name: 'sort_reverse')
  final bool? sortReverse;

  @JsonKey(name: 'filter_rules')
  final List<FilterRuleDto> filterRules;

  @JsonKey(name: 'page_size')
  final int? pageSize;

  /// Can be empty.
  @JsonKey(name: 'display_mode')
  final String? displayMode;

  /// The schema gives no type. What is not a list of text is ignored.
  @JsonKey(name: 'display_fields')
  final Object? displayFields;

  SavedView toEntity() => SavedView(
    id: id,
    name: name,
    icon: icon == null || icon!.isEmpty ? null : icon,
    sortField: sortField == null || sortField!.isEmpty ? null : sortField,
    sortReverse: sortReverse ?? false,
    filterRules: [for (final rule in filterRules) rule.toEntity()],
    pageSize: pageSize,
    displayMode: displayMode == null || displayMode!.isEmpty
        ? null
        : displayMode,
    displayFields: _texts(displayFields),
  );
}

List<String>? _texts(Object? json) => json is List<Object?>
    ? [
        for (final item in json)
          if (item is String) item,
      ]
    : null;

@JsonSerializable(checked: true, createToJson: false, createFieldMap: true)
class FilterRuleDto {
  const FilterRuleDto({required this.ruleType, this.value});

  factory FilterRuleDto.fromJson(Map<String, Object?> json) =>
      _$FilterRuleDtoFromJson(json);

  static Iterable<String> get fields => _$FilterRuleDtoFieldMap.values;

  @JsonKey(name: 'rule_type')
  final int ruleType;

  final String? value;

  FilterRule toEntity() => FilterRule(ruleType, value);
}
