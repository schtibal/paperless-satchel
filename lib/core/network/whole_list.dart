import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/result_page.dart';

/// How often a list is requested, if it changes in the meantime.
const _attempts = 2;

/// What is on the device of a list.
class CachedList<T> extends Equatable {
  const CachedList({required this.items, required this.complete});

  final List<T> items;

  /// Whether the whole list has been retrieved.
  final bool complete;

  @override
  List<Object?> get props => [items, complete];

  // The items are personal.
  @override
  bool get stringify => false;
}

/// What a request for a part of a list brought.
class ListUpdate<T> extends Equatable {
  const ListUpdate(this.arrived, {this.all});

  final List<T> arrived;

  /// The IDs of all that exist, when the whole list has been retrieved.
  final Set<int>? all;

  @override
  List<Object?> get props => [arrived, all];

  @override
  bool get stringify => false;
}

/// Reads all pages of a list, and once more if it changes in the meantime. Only
/// the last update can have [ListUpdate.all]. It has not if the list changed
/// again.
Stream<ListUpdate<T>> readWholeList<T>({
  required Future<ResultPage<T>> Function(int number) page,
  required int Function(T item) idOf,
}) async* {
  for (var attempt = 1; attempt <= _attempts; attempt++) {
    final all = <int>{};
    var changed = false;
    int? count;
    for (var number = 1, more = true; more; number++) {
      final ResultPage<T> result;
      try {
        result = await page(number);
      } on NotFoundException {
        if (number == 1) rethrow;
        break;
      }
      all.addAll(result.items.map(idOf));
      changed = changed || (count ??= result.count) != result.count;
      more = result.hasNext;
      if (!more && !changed && all.length == count) {
        yield ListUpdate(result.items, all: all);
        return;
      }
      yield ListUpdate(result.items);
    }
  }
}
