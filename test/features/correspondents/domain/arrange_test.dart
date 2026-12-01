import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/correspondents/domain/arrange.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';

const _name = CorrespondentSortKey.name;
const _count = CorrespondentSortKey.documentCount;
const _date = CorrespondentSortKey.lastDocument;

void main() {
  Correspondent one(String name, [int count = 0, DateTime? last, int id = 1]) =>
      Correspondent(
        id: id,
        name: name,
        documentCount: count,
        lastDocument: last,
      );

  List<String> names(
    List<Correspondent> all, {
    CorrespondentSortKey key = _name,
    bool descending = false,
    CorrespondentFilter filter = const CorrespondentFilter(),
  }) => [
    for (final correspondent in arrange(
      all,
      filter: filter,
      sort: CorrespondentSort(key: key, descending: descending),
    ))
      correspondent.name,
  ];

  group('by name', () {
    final all = [
      one('Zoe'),
      one('Émile'),
      one('eve'),
      one('Emil'),
      one('apple'),
      one('Banana'),
    ];
    const order = ['apple', 'Banana', 'Emil', 'Émile', 'eve', 'Zoe'];

    test('ignores diacritics and case', () => expect(names(all), order));

    test('can be descending', () {
      expect(names(all, descending: true), order.reversed);
    });

    test('the order of equal names does not depend on how they arrive', () {
      final equal = [
        one('Müller', 0, null, 4),
        one('Muller', 0, null, 3),
        one('muller', 0, null, 2),
        one('Muller', 0, null, 1),
      ];
      final ids = [for (final c in arrange(equal)) c.id];
      expect(ids, [1, 3, 4, 2]);
      expect([for (final c in arrange(equal.reversed)) c.id], ids);
    });
  });

  group('by count', () {
    final all = [one('c', 2), one('b', 10), one('É', 2), one('a')];

    test('equal ones are by name', () {
      expect(names(all, key: _count), ['a', 'c', 'É', 'b']);
    });

    test('also when descending', () {
      expect(names(all, key: _count, descending: true), ['b', 'c', 'É', 'a']);
    });
  });

  group('by date', () {
    final all = [
      one('z'),
      one('new', 1, DateTime(2026, 3)),
      one('é', 1, DateTime(2025)),
      one('d', 1, DateTime(2025)),
      one('A'),
    ];

    test('equal ones are by name, and those without a date last', () {
      expect(names(all, key: _date), ['d', 'é', 'new', 'A', 'z']);
    });

    test('also when descending', () {
      expect(names(all, key: _date, descending: true), [
        'new',
        'd',
        'é',
        'A',
        'z',
      ]);
    });
  });

  group('the filter', () {
    final all = [
      one('Müller', 3, DateTime(2026, 2, 15)),
      one('Muller Ost', 1, DateTime(2025, 11, 20)),
      one('Northwind'),
    ];

    for (final text in ['muller', 'müller', 'MÜLLER', ' Müll ']) {
      test('finds "$text"', () {
        final filter = CorrespondentFilter(name: text);
        expect(filter.isActive, isTrue);
        expect(names(all, filter: filter), ['Müller', 'Muller Ost']);
      });
    }

    for (final (filter, expected) in [
      (const CorrespondentFilter(minCount: 1), ['Müller', 'Muller Ost']),
      (const CorrespondentFilter(minCount: 2), ['Müller']),
      (const CorrespondentFilter(maxCount: 0), ['Northwind']),
      (const CorrespondentFilter(minCount: 1, maxCount: 1), ['Muller Ost']),
      (CorrespondentFilter(from: DateTime(2026, 2, 15)), ['Müller']),
      (CorrespondentFilter(from: DateTime(2026, 2, 16)), <String>[]),
      (CorrespondentFilter(to: DateTime(2025, 11, 20)), ['Muller Ost']),
      (CorrespondentFilter(to: DateTime(2025, 11, 19)), <String>[]),
      (
        CorrespondentFilter(name: 'ost', minCount: 1, to: DateTime(2026)),
        ['Muller Ost'],
      ),
      (const CorrespondentFilter(name: 'ost', minCount: 2), <String>[]),
    ]) {
      test('by ${filter.props} finds $expected', () {
        expect(filter.isActive, isTrue);
        expect(names(all, filter: filter), expected);
      });
    }

    test('is not active without a condition', () {
      expect(const CorrespondentFilter().isActive, isFalse);
      expect(const CorrespondentFilter(name: ' ').isActive, isFalse);
      expect(
        names(all, filter: const CorrespondentFilter(name: ' ')),
        hasLength(3),
      );
    });
  });

  test('the text of a correspondent does not hold its name', () {
    expect('${one('Private')}', isNot(contains('Private')));
    expect(one('x').copyWith(documentCount: 4).documentCount, 4);
    expect(one('x').copyWith(documentCount: 4).name, 'x');
    expect(
      '${const CorrespondentFilter(name: 'Private')}',
      isNot(contains('Private')),
    );
  });
}
