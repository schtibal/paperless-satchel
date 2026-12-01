import 'package:equatable/equatable.dart';

/// Whom documents come from.
class Correspondent extends Equatable {
  const Correspondent({
    required this.id,
    required this.name,
    required this.documentCount,
    this.lastDocument,
  });

  final int id;
  final String name;

  /// Of those that the user may see.
  final int documentCount;

  /// A date without a time. Null without documents.
  final DateTime? lastDocument;

  Correspondent copyWith({
    int? id,
    String? name,
    int? documentCount,
    DateTime? lastDocument,
  }) => Correspondent(
    id: id ?? this.id,
    name: name ?? this.name,
    documentCount: documentCount ?? this.documentCount,
    lastDocument: lastDocument ?? this.lastDocument,
  );

  @override
  List<Object?> get props => [id, name, documentCount, lastDocument];

  // Names stay out of logs.
  @override
  bool get stringify => false;
}
