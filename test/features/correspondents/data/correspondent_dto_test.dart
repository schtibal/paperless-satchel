import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/correspondents/data/correspondent_dto.dart';

import '../../../support/schema_samples.dart';

/// Against the saved schema.
void main() {
  test('reads a correspondent', () {
    for (final sample in schemaSamples(
      readSchema('Correspondent'),
      CorrespondentDto.fields,
    )) {
      expect(CorrespondentDto.fromJson(sample).toEntity().id, 1);
    }
  });

  test('a correspondent without documents has no date', () {
    final dto = CorrespondentDto.fromJson(const {
      'id': 1,
      'name': 'x',
      'document_count': 0,
      'last_correspondence': null,
    });
    expect(dto.toEntity().lastDocument, isNull);
  });
}
