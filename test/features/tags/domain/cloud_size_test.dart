import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/features/tags/domain/cloud_size.dart';

void main() {
  test('more documents are larger', () {
    final sizes = [
      for (final count in [0, 1, 2, 10, 11, 500, 1000])
        cloudSize(count, fewest: 0, most: 1000),
    ];
    for (var i = 1; i < sizes.length; i++) {
      expect(sizes[i], greaterThan(sizes[i - 1]));
    }
    expect(sizes.first, minCloudSize);
    expect(sizes.last, maxCloudSize);
  });

  test('one with far more does not make the others alike', () {
    double size(int count) => cloudSize(count, fewest: 1, most: 10000);
    expect(size(50) - size(5), greaterThan(3));
  });

  test('a small difference looks small', () {
    double size(int count) => cloudSize(count, fewest: 10, most: 11);
    expect(size(11) - size(10), lessThan(2));
  });

  test('if all have the same, all are in the middle', () {
    for (final count in [1, 70]) {
      expect(
        cloudSize(count, fewest: count, most: count),
        (minCloudSize + maxCloudSize) / 2,
      );
    }
  });

  test('without any documents, all are the smallest', () {
    expect(cloudSize(0, fewest: 0, most: 0), minCloudSize);
  });
}
