import 'package:flutter_test/flutter_test.dart';

import '../../tools/src/export_files.dart';

void main() {
  const document = {
    'model': 'documents.document',
    'pk': 7,
    'fields': {'title': '領収書'},
    '__exported_file_name__': '2026-03-09 領収書.pdf',
    '__exported_thumbnail_name__': '2026-03-09 領収書-thumbnail.webp',
    '__exported_archive_name__': '2026-03-09 領収書-archive.pdf',
  };

  test('names files after the document ID', () {
    final plan = planFileNames([document]);

    expect(plan.renames, {
      '2026-03-09 領収書.pdf': '0007.pdf',
      '2026-03-09 領収書-thumbnail.webp': '0007-thumbnail.webp',
      '2026-03-09 領収書-archive.pdf': '0007-archive.pdf',
    });
    expect(plan.records.single, {
      ...document,
      '__exported_file_name__': '0007.pdf',
      '__exported_thumbnail_name__': '0007-thumbnail.webp',
      '__exported_archive_name__': '0007-archive.pdf',
    });
  });

  test('leaves other records and missing files alone', () {
    const records = [
      {'model': 'documents.tag', 'pk': 1},
      {
        'model': 'documents.document',
        'pk': 2,
        '__exported_archive_name__': null,
      },
    ];
    final plan = planFileNames(records);

    expect(plan.renames, isEmpty);
    expect(plan.records, records);
  });
}
