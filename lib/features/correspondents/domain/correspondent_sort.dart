import 'package:equatable/equatable.dart';

enum CorrespondentSortKey { name, documentCount, lastDocument }

/// The order of correspondents.
class CorrespondentSort extends Equatable {
  const CorrespondentSort({
    this.key = CorrespondentSortKey.name,
    this.descending = false,
  });

  final CorrespondentSortKey key;
  final bool descending;

  CorrespondentSort copyWith({CorrespondentSortKey? key, bool? descending}) =>
      CorrespondentSort(
        key: key ?? this.key,
        descending: descending ?? this.descending,
      );

  @override
  List<Object?> get props => [key, descending];
}
