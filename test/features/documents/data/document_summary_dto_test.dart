import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/features/documents/data/document_summary_dto.dart';

import '../../../support/schema_samples.dart';

void main() {
  test('reads what the saved schema allows', () {
    // Lists of objects, which the samples do not support.
    const lists = {'notes', 'custom_fields'};
    final schema = readSchema('Document');
    final samples = schemaSamples(
      schema,
      DocumentSummaryDto.fields.where((field) => !lists.contains(field)),
    );
    for (final sample in samples) {
      final dto = DocumentSummaryDto.fromJson({
        ...sample,
        'notes': [
          {'id': 1},
        ],
        'custom_fields': [
          {'field': 4, 'value': 'Text'},
        ],
      });
      expect(dto.id, 1);
    }
    final properties = schema['properties']! as Map<String, Object?>;
    expect(properties.keys, containsAll(DocumentSummaryDto.fields));
    final instance = readSchema('CustomFieldInstance')['properties']!;
    expect(
      (instance as Map<String, Object?>).keys,
      containsAll(['field', 'value']),
    );
  });

  test('a page has the form in the saved schema', () {
    final schema = readSchema('PaginatedDocumentList');
    for (final sample in schemaSamples(schema, ['count', 'next'])) {
      final page = ResultPage.fromJson({
        ...sample,
        'results': <Object?>[],
      }, DocumentSummaryDto.fromJson);
      expect(page.count, 1);
      expect(page.hasNext, sample['next'] != null);
    }
    final properties = schema['properties']! as Map<String, Object?>;
    expect(properties['results'], {
      'type': 'array',
      'items': {r'$ref': '#/components/schemas/Document'},
    });
  });
}
