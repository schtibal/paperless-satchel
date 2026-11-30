import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/features/documents/data/document_summary_dto.dart';

import '../../../support/schema_samples.dart';

void main() {
  test('reads what the saved schema allows', () {
    final samples = schemaSamples(
      readSchema('Document'),
      DocumentSummaryDto.fields,
    );
    for (final sample in samples) {
      expect(DocumentSummaryDto.fromJson(sample).id, 1);
    }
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
