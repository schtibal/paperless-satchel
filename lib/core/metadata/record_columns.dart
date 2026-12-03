import 'dart:convert';

import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';

final _hexColor = RegExp(r'^#[0-9a-fA-F]{6}$');

/// The ID of a record in an answer. Null if it has none.
int? recordId(JsonObject json) => switch (json['id']) {
  final int id => id,
  _ => null,
};

/// A moment in an answer, in microseconds since 1970. Null if it is not one.
int? recordMoment(JsonObject json, String key) => switch (json[key]) {
  final String text => DateTime.tryParse(text)?.microsecondsSinceEpoch,
  _ => null,
};

/// The IDs that a field of a document has, such as its tags.
List<int> recordIds(JsonObject json, String key) => switch (json[key]) {
  final int id => [id],
  final List<Object?> ids => ids.whereType<int>().toList(),
  _ => const [],
};

// The columns of a record, from what an answer has. What it has no field for is
// absent, so that it stays as it is. Null if a field cannot be read.

SavedDocumentsCompanion? documentColumns(
  JsonObject json,
  int id,
  int retrieved,
) => _readable(
  () => SavedDocumentsCompanion(
    id: Value(id),
    title: _given<String>(json, 'title'),
    created: _givenAs(json, 'created', _date),
    added: _givenAs(json, 'added', _moment),
    modified: _givenAs(json, 'modified', _moment),
    correspondent: _nullable<int>(json, 'correspondent'),
    documentType: _nullable<int>(json, 'document_type'),
    tags: _givenAs(json, 'tags', (List<Object?> ids) {
      if (ids.any((id) => id is! int)) return null;
      return ',${[for (final id in ids) '$id,'].join()}';
    }),
    storagePath: _nullable<int>(json, 'storage_path'),
    owner: _nullable<int>(json, 'owner'),
    shared: _nullableAs(json, 'is_shared_by_requester', (bool shared) {
      return shared ? 1 : 0;
    }),
    asn: _nullable<int>(json, 'archive_serial_number'),
    pageCount: _nullable<int>(json, 'page_count'),
    notes: _givenAs(json, 'notes', (List<Object?> notes) => notes.length),
    customFields: switch (json['custom_fields']) {
      // None is kept as nothing.
      final List<Object?> values when values.isEmpty => const Value(null),
      final List<Object?> values when values.every(_isFieldValue) => Value(
        jsonEncode(values),
      ),
      _ when json.containsKey('custom_fields') => throw const _Unreadable(),
      _ => const Value.absent(),
    },
    retrieved: Value(retrieved),
  ),
);

CorrespondentsCompanion? correspondentColumns(
  JsonObject json,
  int id,
  int retrieved,
) => _readable(
  () => CorrespondentsCompanion(
    id: Value(id),
    name: _given<String>(json, 'name'),
    documentCount: _given<int>(json, 'document_count'),
    lastDocument: _nullableAs(json, 'last_correspondence', _date),
    retrieved: Value(retrieved),
  ),
);

KnownTagsCompanion? tagColumns(JsonObject json, int id, int retrieved) =>
    _readable(
      () => KnownTagsCompanion(
        id: Value(id),
        name: _given<String>(json, 'name'),
        // One that is not understood is none.
        color: switch (json['color']) {
          final String text when _hexColor.hasMatch(text) => Value(
            0xFF000000 | int.parse(text.substring(1), radix: 16),
          ),
          _ when json.containsKey('color') => const Value(null),
          _ => const Value.absent(),
        },
        documentCount: _nullable<int>(json, 'document_count'),
        retrieved: Value(retrieved),
      ),
    );

DocumentTypesCompanion? documentTypeColumns(
  JsonObject json,
  int id,
  int retrieved,
) => _readable(
  () => DocumentTypesCompanion(
    id: Value(id),
    name: _given<String>(json, 'name'),
    documentCount: _nullable<int>(json, 'document_count'),
    retrieved: Value(retrieved),
  ),
);

/// Whether a new row can be made of [columns].
bool isComplete(UpdateCompanion<Object?> columns) => switch (columns) {
  CorrespondentsCompanion(:final name, :final documentCount) =>
    name.present && documentCount.present,
  KnownTagsCompanion(:final name) => name.present,
  DocumentTypesCompanion(:final name) => name.present,
  _ => true,
};

bool _isFieldValue(Object? value) =>
    value is Map<String, Object?> && value['field'] is int;

class _Unreadable implements Exception {
  const _Unreadable();
}

T? _readable<T>(T Function() columns) {
  try {
    return columns();
  } on _Unreadable {
    return null;
  }
}

/// The date of a date or a moment, such as 2026-01-15.
String? _date(String text) =>
    DateTime.tryParse(text)?.toIso8601String().substring(0, 10);

int? _moment(String text) => DateTime.tryParse(text)?.microsecondsSinceEpoch;

/// A field that is not null when it is there.
Value<T> _given<T extends Object>(JsonObject json, String key) =>
    _givenAs<T, T>(json, key, (value) => value);

/// A field of type [F] that is not null when it is there, converted.
Value<T> _givenAs<F, T extends Object>(
  JsonObject json,
  String key,
  T? Function(F value) convert,
) {
  if (!json.containsKey(key)) return const Value.absent();
  return Value(_read(json[key], convert));
}

/// A field that can be null.
Value<T?> _nullable<T extends Object>(JsonObject json, String key) =>
    _nullableAs<T, T>(json, key, (value) => value);

Value<T?> _nullableAs<F, T extends Object>(
  JsonObject json,
  String key,
  T? Function(F value) convert,
) {
  if (!json.containsKey(key)) return const Value.absent();
  final value = json[key];
  return Value(value == null ? null : _read(value, convert));
}

T _read<F, T extends Object>(Object? value, T? Function(F value) convert) =>
    (value is F ? convert(value) : null) ?? (throw const _Unreadable());
