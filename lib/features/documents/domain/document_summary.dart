import 'package:equatable/equatable.dart';

/// What a list shows of a document.
class DocumentSummary extends Equatable {
  const DocumentSummary({
    required this.id,
    required this.title,
    required this.created,
  });

  final int id;
  final String title;

  /// A date without a time.
  final DateTime created;

  DocumentSummary copyWith({int? id, String? title, DateTime? created}) {
    return DocumentSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      created: created ?? this.created,
    );
  }

  @override
  List<Object?> get props => [id, title, created];

  // Titles stay out of logs.
  @override
  bool get stringify => false;
}
