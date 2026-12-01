import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';

import '../../../support/fake_documents.dart';

void main() {
  const tax = DocumentTag(id: 5, name: 'Tax');
  const bank = DocumentTag(id: 6, name: 'bank');
  const names = DocumentNames(
    correspondents: {3: 'Northwind'},
    tags: {5: tax, 6: bank},
  );
  const loading = DocumentNames();
  final none = fakeDocuments.last;
  final document = none.copyWith(correspondentId: 3, tagIds: [5, 6]);
  final hidden = none.copyWith(correspondentId: 4, tagIds: [7]);

  test('are found by ID, the tags in the order of their names', () {
    expect(names.correspondentOf(document), 'Northwind');
    expect(names.tagsOf(document), [bank, tax]);
  });

  test('are empty while they are on the way', () {
    expect(loading.correspondentOf(document), '');
    expect(loading.tagsOf(document), isEmpty);
  });

  test('are missing when the user may not see them', () {
    expect(names.correspondentOf(hidden), isNull);
    expect(names.tagsOf(hidden), isNull);
    expect(names.tagsOf(hidden.copyWith(tagIds: [7, 5])), [tax]);
  });

  for (final names in [names, loading]) {
    test('are missing when the document has none', () {
      expect(names.correspondentOf(none), isNull);
      expect(names.tagsOf(none), isNull);
    });
  }

  test('stay out of logs', () {
    expect('$names', isNot(contains('Northwind')));
  });
}
