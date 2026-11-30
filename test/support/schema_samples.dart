import 'dart:convert';
import 'dart:io';

import '../../tools/src/api_schema.dart';

/// The schema [name] that is saved in the repository.
Map<String, Object?> readSchema(String name) {
  final saved = jsonDecode(File(savedSchema).readAsStringSync());
  return (saved as Map<String, Object?>)[name]! as Map<String, Object?>;
}

/// JSON that [schema] allows, with only these [fields]: one with every field
/// set, and for each field that can be null, one where it is.
///
/// Throws if there is no such field, or if its type is not supported here.
List<Map<String, Object?>> schemaSamples(
  Map<String, Object?> schema,
  Iterable<String> fields,
) {
  final all = schema['properties']! as Map<String, Object?>;
  final properties = {
    for (final field in fields)
      field:
          (all[field] ?? (throw StateError('There is no field $field')))
              as Map<String, Object?>,
  };
  final full = {
    for (final MapEntry(:key, :value) in properties.entries)
      key: _value(key, value),
  };
  return [
    full,
    for (final MapEntry(:key, :value) in properties.entries)
      if (value['nullable'] == true) {...full, key: null},
  ];
}

Object _value(String name, Map<String, Object?> property) {
  return switch ((property['type'], property['format'])) {
    ('integer', _) => 1,
    ('number', _) => 1.5,
    ('boolean', _) => true,
    ('string', 'date') => '2026-01-15',
    ('string', 'date-time') => '2026-01-15T10:30:00+01:00',
    ('string', _) => 'text',
    ('array', _) => [_value(name, property['items']! as Map<String, Object?>)],
    final other => throw StateError('$name has the type $other'),
  };
}
