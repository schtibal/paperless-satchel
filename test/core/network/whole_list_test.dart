import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/network/whole_list.dart';

void main() {
  /// Answers with [pages], one after another. Null for one that is gone.
  Future<List<ListUpdate<int>>> read(
    List<ResultPage<int>?> pages, [
    List<int>? asked,
  ]) {
    var next = 0;
    return readWholeList<int>(
      page: (number) async {
        asked?.add(number);
        return pages[next++] ?? (throw const NotFoundException());
      },
      idOf: (item) => item,
    ).toList();
  }

  ResultPage<int> page(List<int> items, int count, {bool more = false}) =>
      ResultPage(items: items, count: count, hasNext: more);

  test('one page is all', () async {
    expect(
      await read([
        page([1, 2], 2),
      ]),
      const [
        ListUpdate([1, 2], all: {1, 2}),
      ],
    );
  });

  test('only the last of several pages says what there is', () async {
    final asked = <int>[];
    final updates = await read([
      page([1, 2], 3, more: true),
      page([3], 3),
    ], asked);
    expect(updates, const [
      ListUpdate([1, 2]),
      ListUpdate([3], all: {1, 2, 3}),
    ]);
    expect(asked, [1, 2]);
  });

  for (final (name, pages) in [
    (
      'another count',
      [
        page([1, 2], 4, more: true),
        page([3], 3),
      ],
    ),
    (
      'another count that fits',
      [
        page([1, 2], 4, more: true),
        page([3, 4], 3),
      ],
    ),
    (
      'one twice',
      [
        page([1, 2], 3, more: true),
        page([2], 3),
      ],
    ),
    (
      'a page that is gone',
      [
        page([1, 2], 3, more: true),
        null,
      ],
    ),
  ]) {
    test('$name makes it start again', () async {
      final asked = <int>[];
      final updates = await read([
        ...pages,
        page([1, 3], 2),
      ], asked);
      expect(updates.last, const ListUpdate([1, 3], all: {1, 3}));
      expect(asked, [1, 2, 1]);
    });

    test('$name twice ends it without all', () async {
      final updates = await read([...pages, ...pages]);
      expect(updates, isNotEmpty);
      expect(updates.every((update) => update.all == null), isTrue);
    });
  }

  test('a first page that is gone is an error', () async {
    await expectLater(read([null]), throwsA(isA<NotFoundException>()));
  });
}
