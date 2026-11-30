import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/api_schema.dart';

void main() {
  const schema = {
    'components': {
      'schemas': {
        'A': {'type': 'object'},
        'B': {'type': 'string'},
      },
    },
  };

  test('only the named parts are kept', () {
    expect(extractSchema(schema, names: ['B']), {
      'B': {'type': 'string'},
    });
  });

  test('a missing part is an error', () {
    expect(() => extractSchema(schema, names: ['C']), throwsStateError);
  });

  test('the saved schema is as the tool writes it', () {
    final text = File(savedSchema).readAsStringSync().replaceAll('\r', '');
    final saved = jsonDecode(text) as Map<String, Object?>;
    expect(saved.keys, usedSchemas);
    expect(text, schemaText(saved));
  });
}
