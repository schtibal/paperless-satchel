import 'package:equatable/equatable.dart';

/// The kinds of custom fields of paperless-ngx 3.5.1.
enum CustomFieldType {
  string,
  url,
  date,
  boolean,
  integer,
  float,
  monetary,
  documentLink,
  select,
  longText;

  /// As the server names it. Null if it is not known.
  static CustomFieldType? parse(String? name) => switch (name) {
    'string' => string,
    'url' => url,
    'date' => date,
    'boolean' => boolean,
    'integer' => integer,
    'float' => float,
    'monetary' => monetary,
    'documentlink' => documentLink,
    'select' => select,
    'longtext' => longText,
    _ => null,
  };
}

/// A custom field, as the server defines it.
class CustomFieldDefinition extends Equatable {
  const CustomFieldDefinition({
    required this.id,
    required this.name,
    this.type,
    this.options = const {},
    this.currency,
  });

  final int id;
  final String name;

  /// Null if it is not known, when its values are shown as they are.
  final CustomFieldType? type;

  /// The labels of a select field, by the ID of their option.
  final Map<String, String> options;

  /// The currency of a money field, such as EUR, if it has one.
  final String? currency;

  @override
  List<Object?> get props => [id, name, type, options, currency];

  @override
  bool get stringify => false;
}

/// The names that the fields of documents need, of one account.
class FieldNames extends Equatable {
  const FieldNames({
    this.documentTypes = const {},
    this.storagePaths = const {},
    this.users = const {},
    this.customFields = const {},
  });

  /// Reads the lists of the server, by their path, such as `users`. What is
  /// not understood is left out.
  factory FieldNames.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const FieldNames();
    Iterable<Map<String, Object?>> records(String kind) => switch (json[kind]) {
      final List<Object?> list => list.whereType<Map<String, Object?>>(),
      _ => const [],
    };
    Map<int, String> names(String kind, String key) => {
      for (final record in records(kind))
        if (record case {'id': final int id})
          if (record[key] case final String name) id: name,
    };
    return FieldNames(
      documentTypes: names('document_types', 'name'),
      storagePaths: names('storage_paths', 'name'),
      users: names('users', 'username'),
      customFields: {
        for (final record in records('custom_fields'))
          if (record case {'id': final int id, 'name': final String name})
            id: _definition(id, name, record),
      },
    );
  }

  static CustomFieldDefinition _definition(
    int id,
    String name,
    Map<String, Object?> record,
  ) {
    final extra = record['extra_data'];
    final data = extra is Map<String, Object?>
        ? extra
        : const <String, Object?>{};
    return CustomFieldDefinition(
      id: id,
      name: name,
      type: CustomFieldType.parse(record['data_type'] as String?),
      options: {
        if (data['select_options'] case final List<Object?> options)
          for (final option in options)
            if (option case {
              'id': final String id,
              'label': final String label,
            })
              id: label,
      },
      currency: switch (data['default_currency']) {
        final String code when code.isNotEmpty => code,
        _ => null,
      },
    );
  }

  /// The names, by ID.
  final Map<int, String> documentTypes;
  final Map<int, String> storagePaths;

  /// The usernames, by ID.
  final Map<int, String> users;

  final Map<int, CustomFieldDefinition> customFields;

  @override
  List<Object?> get props => [documentTypes, storagePaths, users, customFields];

  // Names are personal.
  @override
  bool get stringify => false;
}
