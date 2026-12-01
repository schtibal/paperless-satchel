import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';

void main() {
  const all = DocumentsAddress(DocumentsQuery('a'));
  const tag = DocumentsAddress(DocumentsQuery('a', tagId: 5));
  const found = DocumentsAddress(DocumentsQuery('a', text: 'Café & 1+1=2 ?#'));
  const correspondent = DocumentsAddress(
    DocumentsQuery('a', correspondentId: 3),
  );
  const below = DocumentsAddress(
    DocumentsQuery('a', correspondentId: 3),
    from: OpenedFrom.correspondents,
  );
  const belowTags = DocumentsAddress(
    DocumentsQuery('a', tagId: 5),
    from: OpenedFrom.tags,
  );

  test('lists have addresses of their own', () {
    expect(all.path, '/accounts/a');
    expect(tag.path, '/accounts/a/matching?tag=5');
    expect(correspondent.path, '/accounts/a/matching?correspondent=3');
    expect(below.path, '/accounts/a/correspondents/3');
    expect(belowTags.path, '/accounts/a/tags/5');
    expect(Uri.parse(found.path).path, '/accounts/a/matching');
  });

  test('back leads to where the list was opened', () {
    expect(all.parent, isNull);
    expect(tag.parent, '/accounts/a');
    expect(correspondent.parent, '/accounts/a');
    expect(below.parent, '/accounts/a/correspondents');
    expect(belowTags.parent, '/accounts/a/tags');
  });

  test('documents are below their list', () {
    expect(all.document(7), '/accounts/a/documents/7');
    expect(tag.document(7), '/accounts/a/matching/documents/7?tag=5');
    expect(below.document(7), '/accounts/a/correspondents/3/documents/7');
    expect(belowTags.document(7), '/accounts/a/tags/5/documents/7');
  });

  for (final (index, address) in [tag, found, correspondent].indexed) {
    test('address $index can be read', () {
      for (final path in [address.path, address.document(7, found: 'x')]) {
        expect(
          DocumentsAddress.matching('a', Uri.parse(path).queryParameters),
          address,
        );
      }
    });
  }

  for (final parameters in [
    <String, String>{},
    {'tag': 'x'},
    {'correspondent': ''},
    {'text': ''},
    {'found': 'bill'},
  ]) {
    test('$parameters says nothing', () {
      expect(DocumentsAddress.matching('a', parameters), isNull);
    });
  }

  for (final (index, address) in [all, tag, found, below, belowTags].indexed) {
    test('a document found above list $index is told apart', () {
      const text = 'Müller & co';
      final uri = Uri.parse(address.document(7, found: text));
      expect(DocumentsAddress.foundIn(uri), text);
      expect(DocumentsAddress.foundIn(Uri.parse(address.document(7))), isNull);
    });
  }
}
