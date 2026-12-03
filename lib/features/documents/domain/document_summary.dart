import 'package:equatable/equatable.dart';

/// What a list shows of a document.
class DocumentSummary extends Equatable {
  const DocumentSummary({
    required this.id,
    required this.title,
    required this.created,
    required this.modified,
    required this.added,
    this.correspondentId,
    this.documentTypeId,
    this.tagIds = const [],
    this.storagePathId,
    this.ownerId,
    this.shared,
    this.asn,
    this.pageCount,
    this.noteCount,
    this.customFields = const [],
  });

  final int id;
  final String title;

  /// A date without a time.
  final DateTime created;

  /// When the server last changed it, in UTC.
  final DateTime modified;

  /// When it was added to the server, in UTC. The browser's order is by it.
  final DateTime added;

  final int? correspondentId;
  final int? documentTypeId;
  final List<int> tagIds;

  final int? storagePathId;

  /// The ID of the user.
  final int? ownerId;

  /// Whether the user shares it with others. Null if not known.
  final bool? shared;

  /// The archive serial number.
  final int? asn;

  final int? pageCount;

  /// Null if not known.
  final int? noteCount;

  final List<CustomFieldValue> customFields;

  /// Whether it comes before [other] in the browser: added later, or at the
  /// same time with a higher ID.
  bool isBefore(DocumentSummary other) =>
      added.isAfter(other.added) ||
      (added.isAtSameMomentAs(other.added) && id > other.id);

  DocumentSummary copyWith({
    int? id,
    String? title,
    DateTime? created,
    DateTime? modified,
    DateTime? added,
    int? correspondentId,
    int? documentTypeId,
    List<int>? tagIds,
    int? storagePathId,
    int? ownerId,
    bool? shared,
    int? asn,
    int? pageCount,
    int? noteCount,
    List<CustomFieldValue>? customFields,
  }) {
    return DocumentSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      created: created ?? this.created,
      modified: modified ?? this.modified,
      added: added ?? this.added,
      correspondentId: correspondentId ?? this.correspondentId,
      documentTypeId: documentTypeId ?? this.documentTypeId,
      tagIds: tagIds ?? this.tagIds,
      storagePathId: storagePathId ?? this.storagePathId,
      ownerId: ownerId ?? this.ownerId,
      shared: shared ?? this.shared,
      asn: asn ?? this.asn,
      pageCount: pageCount ?? this.pageCount,
      noteCount: noteCount ?? this.noteCount,
      customFields: customFields ?? this.customFields,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    created,
    modified,
    added,
    correspondentId,
    documentTypeId,
    tagIds,
    storagePathId,
    ownerId,
    shared,
    asn,
    pageCount,
    noteCount,
    customFields,
  ];

  // Titles stay out of logs.
  @override
  bool get stringify => false;
}

/// The value of a custom field of a document, as the server gives it.
class CustomFieldValue extends Equatable {
  const CustomFieldValue(this.fieldId, this.value);

  final int fieldId;

  /// Text, a number, a yes or no, or a list of document IDs. Null if empty.
  final Object? value;

  @override
  List<Object?> get props => [fieldId, value];

  // Values are personal.
  @override
  bool get stringify => false;
}
