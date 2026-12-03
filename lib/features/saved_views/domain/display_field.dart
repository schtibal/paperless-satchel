import 'package:equatable/equatable.dart';

import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';

/// What a field of a document is.
enum FieldKind {
  title,
  created,
  added,
  tags,
  correspondent,
  documentType,
  storagePath,
  notes,
  owner,
  shared,
  asn,
  pages,
  customField,
}

/// A field that a saved view shows of each document.
class DisplayField extends Equatable {
  const DisplayField(this.kind, [this.customFieldId]);

  /// As the web app names it, such as `created` or `custom_field_4`. Null if
  /// it is not known.
  static DisplayField? parse(String saved) {
    if (saved.startsWith(_customField)) {
      final id = int.tryParse(saved.substring(_customField.length));
      return id == null ? null : DisplayField(FieldKind.customField, id);
    }
    final kind = _names[saved];
    return kind == null ? null : DisplayField(kind);
  }

  static const _customField = 'custom_field_';

  static const _names = {
    'title': FieldKind.title,
    'created': FieldKind.created,
    'added': FieldKind.added,
    'tag': FieldKind.tags,
    'correspondent': FieldKind.correspondent,
    'documenttype': FieldKind.documentType,
    'storagepath': FieldKind.storagePath,
    'note': FieldKind.notes,
    'owner': FieldKind.owner,
    'shared': FieldKind.shared,
    'asn': FieldKind.asn,
    'pagecount': FieldKind.pages,
  };

  final FieldKind kind;

  /// For a custom field.
  final int? customFieldId;

  /// The permission that the user needs to see it, if any.
  String? get permission => switch (kind) {
    FieldKind.tags => 'view_tag',
    FieldKind.correspondent => 'view_correspondent',
    FieldKind.documentType => 'view_documenttype',
    FieldKind.storagePath => 'view_storagepath',
    FieldKind.notes => 'view_note',
    FieldKind.owner => 'view_user',
    FieldKind.customField => 'view_customfield',
    FieldKind.title ||
    FieldKind.created ||
    FieldKind.added ||
    FieldKind.shared ||
    FieldKind.asn ||
    FieldKind.pages => null,
  };

  @override
  List<Object?> get props => [kind, customFieldId];
}

/// What the web app's dashboard shows when a view has no fields.
const dashboardDefaultFields = [
  DisplayField(FieldKind.created),
  DisplayField(FieldKind.title),
  DisplayField(FieldKind.tags),
  DisplayField(FieldKind.correspondent),
];

/// The fields of [saved] that are known and that [user] may see, with the
/// custom fields of [customFieldIds] only. [defaults] if [saved] is null or
/// empty.
List<DisplayField> displayFields(
  List<String>? saved, {
  required List<DisplayField> defaults,
  required ServerUser user,
  required Set<int> customFieldIds,
}) {
  final fields = saved == null || saved.isEmpty
      ? defaults
      : saved.map(DisplayField.parse).nonNulls;
  return [
    for (final field in fields)
      if ((field.permission == null || user.may(field.permission!)) &&
          (field.kind != FieldKind.customField ||
              customFieldIds.contains(field.customFieldId)))
        field,
  ];
}
