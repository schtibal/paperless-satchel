import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/domain/arrange_tags.dart';
import 'package:paperless_satchel/features/tags/domain/tag_sort.dart';

void main() {
  var nextId = 0;
  DocumentTag one(String name, [int? count]) =>
      DocumentTag(id: nextId++, name: name, documentCount: count);

  setUp(() => nextId = 0);

  List<String> names(
    List<DocumentTag> tags, {
    String text = '',
    TagSort sort = const TagSort(),
  }) => [for (final tag in arrangeTags(tags, text: text, sort: sort)) tag.name];

  group('searching', () {
    for (final (text, found) in [
      ('', ['mytag', 'other', 'Tagged', 'vintage']),
      ('  ', ['mytag', 'other', 'Tagged', 'vintage']),
      ('t', ['mytag', 'other', 'Tagged', 'vintage']),
      ('y', ['mytag']),
      ('tag', ['mytag', 'Tagged', 'vintage']),
      ('TAG', ['mytag', 'Tagged', 'vintage']),
      (' tag ', ['mytag', 'Tagged', 'vintage']),
      ('tag e', <String>[]),
      ('x', <String>[]),
    ]) {
      test('"$text" finds $found', () {
        final tags = [
          for (final name in ['other', 'vintage', 'Tagged', 'mytag']) one(name),
        ];
        expect(names(tags, text: text), found);
      });
    }

    for (final text in ['muller', 'müller', 'MÜLLER']) {
      test('"$text" ignores diacritics', () {
        final tags = [one('Zoë Müller'), one('Muller'), one('Mill')];
        expect(names(tags, text: text), ['Muller', 'Zoë Müller']);
      });
    }
  });

  group('sorting', () {
    test('by name ignores case and diacritics', () {
      final tags = [
        for (final name in ['Zoo', 'Émile', 'apple', 'Frost', 'Eden'])
          one(name),
      ];
      const order = ['apple', 'Eden', 'Émile', 'Frost', 'Zoo'];
      expect(names(tags), order);
      expect(
        names(tags, sort: const TagSort(descending: true)),
        order.reversed,
      );
    });

    test('equal names have a fixed order', () {
      final tags = [one('x'), one('x'), one('X')];
      expect(
        [for (final tag in arrangeTags(tags)) tag.id],
        [for (final tag in arrangeTags(tags.reversed)) tag.id],
      );
    });

    test('by documents has equal ones by name, and unknown ones last', () {
      final tags = [
        one('unknown'),
        one('few', 2),
        one('None', 0),
        one('many', 1000),
        one('also few', 2),
        one('also unknown'),
      ];
      const sort = TagSort(key: TagSortKey.documentCount);
      const unknown = ['also unknown', 'unknown'];
      expect(names(tags, sort: sort), [
        'None',
        'also few',
        'few',
        'many',
        ...unknown,
      ]);
      expect(names(tags, sort: sort.copyWith(descending: true)), [
        'many',
        'also few',
        'few',
        'None',
        ...unknown,
      ]);
    });
  });
}
