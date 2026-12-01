import 'package:equatable/equatable.dart';

enum TagSortKey { name, documentCount }

/// The order of tags.
class TagSort extends Equatable {
  const TagSort({this.key = TagSortKey.name, this.descending = false});

  final TagSortKey key;
  final bool descending;

  TagSort copyWith({TagSortKey? key, bool? descending}) =>
      TagSort(key: key ?? this.key, descending: descending ?? this.descending);

  @override
  List<Object?> get props => [key, descending];
}
