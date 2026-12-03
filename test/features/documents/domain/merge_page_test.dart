import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/domain/merge_page.dart';

/// The documents and how many are confirmed, in a list, which compares its
/// items.
List<Object> _merge(
  List<int> shown,
  List<int> page, {
  required int start,
  bool last = false,
}) {
  final (documents, confirmed) = mergeAt(
    shown,
    page,
    start: start,
    last: last,
    idOf: (id) => id,
  );
  return [documents, confirmed];
}

void main() {
  group('a page by position', () {
    test('the first in place of what was shown', () {
      expect(_merge([], [5, 2, 6], start: 0), [
        [5, 2, 6],
        3,
      ]);
    });

    test('the first keeps those after it, which are not confirmed', () {
      expect(_merge([5, 2, 6, 1, 9], [3, 5], start: 0), [
        [3, 5, 6, 1, 9],
        2,
      ]);
    });

    test('a later one goes after those before it', () {
      expect(_merge([5, 2], [6, 1], start: 2), [
        [5, 2, 6, 1],
        4,
      ]);
    });

    test('a later one in place of those at its positions', () {
      expect(_merge([5, 2, 6, 1, 9, 8], [7, 4], start: 2), [
        [5, 2, 7, 4, 9, 8],
        4,
      ]);
    });

    test('removes what it has from elsewhere', () {
      expect(_merge([5, 2, 6, 1], [2, 8], start: 2), [
        [5, 2, 8],
        3,
      ]);
    });

    test('the last removes all after it', () {
      expect(_merge([5, 2, 6, 1], [3], start: 0, last: true), [
        [3],
        1,
      ]);
      expect(_merge([5, 2, 6, 1], [7], start: 2, last: true), [
        [5, 2, 7],
        3,
      ]);
    });

    test('an empty last page after the first removes those after', () {
      expect(_merge([5, 2, 6], [], start: 0, last: true), [<int>[], 0]);
      expect(_merge([5, 2, 6], [], start: 2, last: true), [
        [5, 2],
        2,
      ]);
    });

    test('a document that the page repeats is there once', () {
      expect(_merge([], [5, 2, 5], start: 0), [
        [5, 2],
        2,
      ]);
    });
  });
}
