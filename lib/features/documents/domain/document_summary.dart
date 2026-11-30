import 'package:equatable/equatable.dart';

/// What a list shows of a document.
class DocumentSummary extends Equatable {
  const DocumentSummary({
    required this.id,
    required this.title,
    required this.created,
    required this.modified,
  });

  final int id;
  final String title;

  /// A date without a time.
  final DateTime created;

  /// When the server last changed it, in UTC.
  final DateTime modified;

  DocumentSummary copyWith({
    int? id,
    String? title,
    DateTime? created,
    DateTime? modified,
  }) {
    return DocumentSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      created: created ?? this.created,
      modified: modified ?? this.modified,
    );
  }

  @override
  List<Object?> get props => [id, title, created, modified];

  // Titles stay out of logs.
  @override
  bool get stringify => false;
}
