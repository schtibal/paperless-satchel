import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/data/correspondent_dto.dart';
import 'package:paperless_satchel/features/documents/data/document_type_dto.dart';
import 'package:paperless_satchel/features/documents/data/tag_dto.dart';

import '../../../support/schema_samples.dart';

/// Against the saved schema.
void main() {
  test('reads a correspondent', () {
    for (final sample in schemaSamples(
      readSchema('Correspondent'),
      CorrespondentDto.fields,
    )) {
      expect(CorrespondentDto.fromJson(sample).id, 1);
    }
  });

  test('reads a tag', () {
    for (final sample in schemaSamples(readSchema('Tag'), TagDto.fields)) {
      expect(TagDto.fromJson(sample).id, 1);
    }
  });

  test('reads a document type', () {
    for (final sample in schemaSamples(
      readSchema('DocumentType'),
      DocumentTypeDto.fields,
    )) {
      expect(DocumentTypeDto.fromJson(sample).id, 1);
    }
  });

  for (final (page, item) in [
    ('PaginatedCorrespondentList', 'Correspondent'),
    ('PaginatedTagList', 'Tag'),
    ('PaginatedDocumentTypeList', 'DocumentType'),
  ]) {
    test('$page has the form of a page', () {
      final properties =
          readSchema(page)['properties']! as Map<String, Object?>;
      expect(properties.keys, containsAll(['count', 'next', 'results']));
      expect(properties['results'], {
        'type': 'array',
        'items': {r'$ref': '#/components/schemas/$item'},
      });
    });
  }
}
