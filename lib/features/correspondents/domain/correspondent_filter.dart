import 'package:equatable/equatable.dart';

/// Which correspondents to show. What is null does not matter.
class CorrespondentFilter extends Equatable {
  const CorrespondentFilter({
    this.name = '',
    this.minCount,
    this.maxCount,
    this.from,
    this.to,
  });

  /// A part of the name. Case and diacritics do not matter.
  final String name;

  /// Of documents. Both are included.
  final int? minCount;
  final int? maxCount;

  /// The date of the last document. Both are included.
  final DateTime? from;
  final DateTime? to;

  bool get isActive =>
      name.trim().isNotEmpty ||
      minCount != null ||
      maxCount != null ||
      from != null ||
      to != null;

  @override
  List<Object?> get props => [name, minCount, maxCount, from, to];

  // Names stay out of logs.
  @override
  bool get stringify => false;
}
