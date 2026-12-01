import 'package:equatable/equatable.dart';

/// A document of which no more than this can be seen does not count as seen.
/// Offsets are not exact.
const _tolerance = 0.5;

/// Where the documents of a view are, measured from its top.
sealed class DocumentPlaces extends Equatable {
  const DocumentPlaces();

  int get count;

  /// The height of everything.
  double get extent;

  /// Where to scroll to, to have a document at the top.
  double offsetOf(int index);

  double heightOf(int index);

  /// The first document that can be seen at [offset].
  int indexAt(double offset);
}

/// Documents below each other.
class RowPlaces extends DocumentPlaces {
  RowPlaces(this.heights, {this.bottom = 0}) : _ends = _sums(heights);

  final List<double> heights;

  /// The space below the last.
  final double bottom;

  /// Where each document ends.
  final List<double> _ends;

  static List<double> _sums(List<double> heights) {
    var sum = 0.0;
    return [for (final height in heights) sum += height];
  }

  @override
  int get count => heights.length;

  @override
  double get extent => (_ends.isEmpty ? 0 : _ends.last) + bottom;

  @override
  double offsetOf(int index) => index == 0 ? 0 : _ends[index - 1];

  @override
  double heightOf(int index) => heights[index];

  @override
  int indexAt(double offset) => _first((end) => end > offset + _tolerance);

  /// The first that ends at [offset] or after it.
  int rowAt(double offset) => _first((end) => end >= offset);

  int _first(bool Function(double end) test) {
    var low = 0;
    var high = count - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (test(_ends[middle])) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return low;
  }

  @override
  List<Object?> get props => [heights, bottom];
}

/// Documents beside and below each other.
class GridPlaces extends DocumentPlaces {
  const GridPlaces({
    required this.count,
    required this.columns,
    required this.height,
    required this.spacing,
    required this.top,
    required this.bottom,
  });

  @override
  final int count;

  final int columns;

  /// Of each document.
  final double height;

  /// Between rows.
  final double spacing;

  /// The space above the first row.
  final double top;

  /// The space below the last row.
  final double bottom;

  int get _rows => (count + columns - 1) ~/ columns;

  @override
  double get extent => top + _rows * (height + spacing) - spacing + bottom;

  @override
  double offsetOf(int index) {
    final row = index ~/ columns;
    return row == 0 ? 0 : top + row * (height + spacing);
  }

  @override
  double heightOf(int index) => height;

  @override
  int indexAt(double offset) {
    // Where a row ends, the next is the first that can be seen.
    final passed = offset + _tolerance - top - height;
    final row = passed < 0 ? 0 : 1 + passed ~/ (height + spacing);
    return row.clamp(0, _rows - 1) * columns;
  }

  @override
  List<Object?> get props => [count, columns, height, spacing, top, bottom];
}
