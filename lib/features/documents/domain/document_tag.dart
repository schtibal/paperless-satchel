import 'package:equatable/equatable.dart';

/// A tag as a list shows it.
class DocumentTag extends Equatable {
  const DocumentTag({required this.id, required this.name, this.color});

  final int id;
  final String name;

  /// Opaque, as ARGB. Null if the server's is not understood.
  final int? color;

  DocumentTag copyWith({int? id, String? name, int? color}) => DocumentTag(
    id: id ?? this.id,
    name: name ?? this.name,
    color: color ?? this.color,
  );

  @override
  List<Object?> get props => [id, name, color];

  // Names stay out of logs.
  @override
  bool get stringify => false;
}
