import 'package:flutter_test/flutter_test.dart';

import '../support/schema_samples.dart';

void main() {
  const schema = {
    'properties': {
      'id': {'type': 'integer'},
      'name': {'type': 'string', 'nullable': true},
      'day': {'type': 'string', 'format': 'date'},
      'tags': {
        'type': 'array',
        'items': {'type': 'integer'},
      },
      'other': {r'$ref': '#/components/schemas/Other'},
    },
  };

  test('samples have the fields, and null where it is allowed', () {
    expect(schemaSamples(schema, ['id', 'name', 'day', 'tags']), [
      {
        'id': 1,
        'name': 'text',
        'day': '2026-01-15',
        'tags': [1],
      },
      {
        'id': 1,
        'name': null,
        'day': '2026-01-15',
        'tags': [1],
      },
    ]);
  });

  test('a field that the schema lacks is an error', () {
    expect(() => schemaSamples(schema, ['title']), throwsStateError);
  });

  test('a type that is not supported is an error', () {
    expect(() => schemaSamples(schema, ['other']), throwsStateError);
  });

  test('the saved schemas can be read', () {
    expect(readSchema('Document'), contains('properties'));
  });
}
