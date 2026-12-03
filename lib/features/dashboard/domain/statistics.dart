import 'package:equatable/equatable.dart';

/// How many documents of a file type there are.
typedef FileTypeCount = ({String mimeType, int count});

/// The statistics of the server, as far as the user may see them.
class Statistics extends Equatable {
  const Statistics({
    required this.documentsTotal,
    this.documentsInbox,
    this.inboxTags = const [],
    this.characterCount = 0,
    this.currentAsn,
    this.fileTypes = const [],
  });

  /// Reads the answer of `/api/statistics/`. Null if it is not one.
  static Statistics? fromJson(Object? json) {
    if (json case {'documents_total': final int total}) {
      json as Map<String, Object?>;
      return Statistics(
        documentsTotal: total,
        documentsInbox: switch (json['documents_inbox']) {
          final int count => count,
          _ => null,
        },
        inboxTags: [
          if (json['inbox_tags'] case final List<Object?> ids)
            ...ids.whereType<int>(),
        ],
        characterCount: switch (json['character_count']) {
          final int count => count,
          _ => 0,
        },
        // The server says 0 when no document has one.
        currentAsn: switch (json['current_asn']) {
          final int asn when asn > 0 => asn,
          _ => null,
        },
        fileTypes: [
          if (json['document_file_type_counts'] case final List<Object?> types)
            for (final type in types)
              if (type case {
                'mime_type': final String mimeType,
                'mime_type_count': final int count,
              })
                (mimeType: mimeType, count: count),
        ],
      );
    }
    return null;
  }

  final int documentsTotal;

  /// Null if the server has no inbox tag.
  final int? documentsInbox;

  final List<int> inboxTags;
  final int characterCount;

  /// Null if no document has one.
  final int? currentAsn;

  /// The most first.
  final List<FileTypeCount> fileTypes;

  @override
  List<Object?> get props => [
    documentsTotal,
    documentsInbox,
    inboxTags,
    characterCount,
    currentAsn,
    fileTypes,
  ];
}
