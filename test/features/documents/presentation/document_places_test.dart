import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/documents/presentation/document_places.dart';

void main() {
  group('rows', () {
    final places = RowPlaces(const [40, 60, 80], bottom: 10);

    test('are below each other', () {
      expect([for (var i = 0; i < 3; i++) places.offsetOf(i)], [0, 40, 100]);
      expect(places.heightOf(1), 60);
      expect(places.extent, 190);
      expect(places.count, 3);
    });

    for (final (offset, index) in [
      (-20.0, 0),
      (0.0, 0),
      (39.0, 0),
      (39.9, 1),
      (40.0, 1),
      (99.0, 1),
      (100.0, 2),
      (185.0, 2),
      (500.0, 2),
    ]) {
      test('$index is at $offset', () => expect(places.indexAt(offset), index));
    }
  });

  group('a grid', () {
    const places = GridPlaces(
      count: 8,
      columns: 3,
      height: 100,
      spacing: 16,
      top: 8,
      bottom: 24,
    );

    test('has rows', () {
      // The first row shows the space above it.
      expect(
        [for (var i = 0; i < 8; i++) places.offsetOf(i)],
        [0, 0, 0, 124, 124, 124, 240, 240],
      );
      expect(places.heightOf(4), 100);
      expect(places.extent, 8 + 3 * 100 + 2 * 16 + 24);
    });

    for (final (offset, index) in [
      (-20.0, 0),
      (0.0, 0),
      (107.0, 0),
      // Between rows: the next is the first that can be seen.
      (110.0, 3),
      (124.0, 3),
      (223.0, 3),
      (240.0, 6),
      (339.0, 6),
      (900.0, 6),
    ]) {
      test('$index is at $offset', () => expect(places.indexAt(offset), index));
    }
  });

  test('every document is at its own offset', () {
    final rows = RowPlaces([for (var i = 0; i < 1000; i++) 40 + i % 7 / 3]);
    const grid = GridPlaces(
      count: 1000,
      columns: 4,
      height: 268.3,
      spacing: 16,
      top: 8,
      bottom: 24,
    );
    for (var i = 0; i < 1000; i++) {
      expect(rows.indexAt(rows.offsetOf(i)), i);
      expect(grid.indexAt(grid.offsetOf(i)), i - i % 4);
    }
  });

  test('are equal when all is in the same place', () {
    expect(RowPlaces(const [1, 2]), RowPlaces(const [1, 2]));
    expect(RowPlaces(const [1, 2]), isNot(RowPlaces(const [1, 3])));
  });
}
