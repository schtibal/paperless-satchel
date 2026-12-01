import 'package:equatable/equatable.dart';

final _hexColor = RegExp(r'^#[0-9a-fA-F]{6}$');

/// A tag as a list shows it.
class DocumentTag extends Equatable {
  const DocumentTag({required this.id, required this.name, this.color});

  final int id;
  final String name;

  /// Opaque, as ARGB. Null if the server's is not understood.
  final int? color;

  /// Reads a color such as `#a6cee3`. Null if it is not one.
  static int? parseColor(String? text) =>
      text != null && _hexColor.hasMatch(text)
      ? 0xFF000000 | int.parse(text.substring(1), radix: 16)
      : null;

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
