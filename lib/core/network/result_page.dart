import 'package:equatable/equatable.dart';
import 'package:json_annotation/json_annotation.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';

/// A page of a list on the server.
class ResultPage<T> extends Equatable {
  const ResultPage({
    required this.items,
    required this.count,
    required this.hasNext,
  });

  /// Reads the answer to a request for a page, with [item] for each entry.
  ///
  /// The link to the next page only says that there is one. It is not followed,
  /// because it can have another scheme or host.
  factory ResultPage.fromJson(
    Map<String, Object?> json,
    T Function(Map<String, Object?> json) item,
  ) {
    if (json case {
      'count': final int count,
      'next': final String? next,
      'results': final List<Object?> results,
    }) {
      return ResultPage(
        items: [for (final result in results) _read(result, item)],
        count: count,
        hasNext: next != null,
      );
    }
    throw const UnexpectedAnswerException();
  }

  final List<T> items;

  /// How many items all pages have.
  final int count;

  final bool hasNext;

  ResultPage<R> map<R>(R Function(T item) convert) => ResultPage(
    items: [for (final item in items) convert(item)],
    count: count,
    hasNext: hasNext,
  );

  static T _read<T>(Object? json, T Function(Map<String, Object?> json) item) {
    if (json is! Map<String, Object?>) throw const UnexpectedAnswerException();
    try {
      return item(json);
    } on CheckedFromJsonException {
      // Not passed on, because it repeats the answer.
      throw const UnexpectedAnswerException();
    }
  }

  @override
  List<Object?> get props => [items, count, hasNext];

  // The items are personal.
  @override
  bool get stringify => false;
}
