import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';

/// A view has a rule that this app does not know, from a newer server. Its
/// documents could be wrong.
class UnknownFilterRuleException implements Exception {
  const UnknownFilterRuleException(this.type);

  final int type;

  @override
  String toString() => 'UnknownFilterRuleException($type)';
}

enum _Kind { single, multi, boolean }

/// How a rule type is sent. [isNull] is the parameter for "has none" (a null
/// value) and "has any" (-1).
typedef _RuleType = ({String name, _Kind kind, String? isNull});

_RuleType _single(String name) =>
    (name: name, kind: _Kind.single, isNull: null);
_RuleType _multi(String name) => (name: name, kind: _Kind.multi, isNull: null);
_RuleType _boolean(String name) =>
    (name: name, kind: _Kind.boolean, isNull: null);
_RuleType _withNull(String name, String isNull) =>
    (name: name, kind: _Kind.single, isNull: isNull);

/// The parameters of text searches. The web app sends the old ones (rule types
/// 0 and 19) with the parameters of the new search too.
const _titleSearch = 'title_search';
const _textSearch = 'text';

/// The rule types of paperless-ngx 3.5.1, by number, as in
/// src-ui/src/app/data/filter-rule-type.ts.
final _types = <int, _RuleType>{
  0: _single(_titleSearch),
  1: _single('content__icontains'),
  2: _single('archive_serial_number'),
  3: _withNull('correspondent__id', 'correspondent__isnull'),
  4: _withNull('document_type__id', 'document_type__isnull'),
  5: _boolean('is_in_inbox'),
  6: _multi('tags__id__all'),
  7: _boolean('is_tagged'),
  8: _single('created__date__lt'),
  9: _single('created__date__gt'),
  10: _single('created__year'),
  11: _single('created__month'),
  12: _single('created__day'),
  13: _single('added__date__lt'),
  14: _single('added__date__gt'),
  15: _single('modified__date__lt'),
  16: _single('modified__date__gt'),
  17: _multi('tags__id__none'),
  18: _boolean('archive_serial_number__isnull'),
  19: _single(_textSearch),
  20: _single('query'),
  21: _single('more_like_id'),
  22: _multi('tags__id__in'),
  23: _single('archive_serial_number__gt'),
  24: _single('archive_serial_number__lt'),
  25: _withNull('storage_path__id', 'storage_path__isnull'),
  26: _multi('correspondent__id__in'),
  27: _multi('correspondent__id__none'),
  28: _multi('document_type__id__in'),
  29: _multi('document_type__id__none'),
  30: _multi('storage_path__id__in'),
  31: _multi('storage_path__id__none'),
  32: _single('owner__id'),
  33: _multi('owner__id__in'),
  34: _boolean('owner__isnull'),
  35: _multi('owner__id__none'),
  36: _single('custom_fields__icontains'),
  37: _multi('shared_by__id'),
  38: _multi('custom_fields__id__all'),
  39: _multi('custom_fields__id__in'),
  40: _multi('custom_fields__id__none'),
  41: _boolean('has_custom_fields'),
  42: _single('custom_field_query'),
  43: _single('created__date__lte'),
  44: _single('created__date__gte'),
  45: _single('added__date__lte'),
  46: _single('added__date__gte'),
  47: _single('mime_type'),
  48: _single(_titleSearch),
  49: _single(_textSearch),
  50: _boolean('has_duplicates'),
};

/// The value of a rule that stands for "has any".
const _any = '-1';

/// The query parameters of `/api/documents/` that [rules] stand for, as the web
/// app makes them. Throws [UnknownFilterRuleException].
Map<String, String> filterParameters(List<FilterRule> rules) {
  final parameters = <String, String>{};
  for (final rule in rules) {
    final type = _types[rule.type];
    if (type == null) throw UnknownFilterRuleException(rule.type);
    final value = rule.value;
    if (type.isNull case final isNull? when value == null || value == _any) {
      parameters[isNull] = value == null ? '1' : '0';
      continue;
    }
    switch (type.kind) {
      case _Kind.boolean:
        parameters[type.name] = value == 'true' || value == '1' ? '1' : '0';
      case _Kind.multi when value != null:
        parameters.update(
          type.name,
          (before) => '$before,$value',
          ifAbsent: () => value,
        );
      case _Kind.single when value != null:
        parameters[type.name] = value;
      case _Kind.multi || _Kind.single:
      // The web app sends nothing for it.
    }
  }
  return parameters;
}

/// The parameters with which the server searches in its index, and reads
/// `ordering` as one field.
const _indexSearches = {_textSearch, _titleSearch, 'query', 'more_like_id'};

/// Sort fields after which the server allows no other.
const _customField = 'custom_field_';

/// The `ordering` parameter for a view that sorts by [field], or null for the
/// order of the server. [parameters] are those of its rules.
///
/// The ID follows as a tie-breaker, so that pages do not repeat or skip
/// documents with the same value, where the server allows that.
String? viewOrdering(
  String? field, {
  required bool reverse,
  required Map<String, String> parameters,
}) {
  if (field == null || field.isEmpty) return null;
  final sign = reverse ? '-' : '';
  final alone =
      field == 'id' ||
      field == 'score' ||
      field.startsWith(_customField) ||
      parameters.keys.any(_indexSearches.contains);
  return alone ? '$sign$field' : '$sign$field,${sign}id';
}
