import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/field_names.dart';
import 'package:paperless_satchel/features/documents/presentation/field_texts.dart';
import 'package:paperless_satchel/features/saved_views/domain/display_field.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/schema_samples.dart';

const _names = FieldNames(
  documentTypes: {4: 'Invoice'},
  storagePaths: {2: 'Archive'},
  users: {3: 'jdoe'},
  customFields: {
    10: CustomFieldDefinition(
      id: 10,
      name: 'Note',
      type: CustomFieldType.string,
    ),
    11: CustomFieldDefinition(id: 11, name: 'Site', type: CustomFieldType.url),
    12: CustomFieldDefinition(id: 12, name: 'Due', type: CustomFieldType.date),
    13: CustomFieldDefinition(
      id: 13,
      name: 'Paid',
      type: CustomFieldType.boolean,
    ),
    14: CustomFieldDefinition(
      id: 14,
      name: 'Count',
      type: CustomFieldType.integer,
    ),
    15: CustomFieldDefinition(
      id: 15,
      name: 'Rate',
      type: CustomFieldType.float,
    ),
    16: CustomFieldDefinition(
      id: 16,
      name: 'Amount',
      type: CustomFieldType.monetary,
      currency: 'USD',
    ),
    17: CustomFieldDefinition(
      id: 17,
      name: 'Links',
      type: CustomFieldType.documentLink,
    ),
    18: CustomFieldDefinition(
      id: 18,
      name: 'Status',
      type: CustomFieldType.select,
      options: {'a1': 'Open'},
    ),
    19: CustomFieldDefinition(
      id: 19,
      name: 'Text',
      type: CustomFieldType.longText,
    ),
    20: CustomFieldDefinition(id: 20, name: 'Odd'),
  },
);

final _document = DocumentSummary(
  id: 7,
  title: 'Bill',
  created: DateTime(2026, 1, 15),
  modified: DateTime.utc(2026, 2),
  added: DateTime.utc(2026, 2, 3, 10),
  correspondentId: 1,
  documentTypeId: 4,
  storagePathId: 2,
  ownerId: 3,
  shared: true,
  asn: 42,
  pageCount: 3,
  noteCount: 2,
  customFields: const [
    CustomFieldValue(10, 'Hello'),
    CustomFieldValue(11, 'https://example.com/a'),
    CustomFieldValue(12, '2026-03-01'),
    CustomFieldValue(13, false),
    CustomFieldValue(14, 1234),
    CustomFieldValue(15, 0.5),
    CustomFieldValue(16, 'EUR12.50'),
    CustomFieldValue(17, [5, 6]),
    CustomFieldValue(18, 'a1'),
    CustomFieldValue(19, 'A longer text'),
    CustomFieldValue(20, 'as it is'),
  ],
);

final _texts = FieldTexts(
  l10n: AppLocalizationsEn(),
  material: const DefaultMaterialLocalizations(),
  locale: 'en_US',
  names: _names,
  correspondents: const {1: 'Northwind'},
);

String? _text(FieldKind kind, [int? id]) =>
    _texts.text(DisplayField(kind, id), _document);

void main() {
  test('each field of a document', () {
    expect(_text(FieldKind.created), 'Jan 15, 2026');
    expect(_text(FieldKind.added), 'Feb 3, 2026');
    expect(_text(FieldKind.correspondent), 'Northwind');
    expect(_text(FieldKind.documentType), 'Invoice');
    expect(_text(FieldKind.storagePath), 'Archive');
    expect(_text(FieldKind.owner), 'jdoe');
    expect(_text(FieldKind.notes), '2 notes');
    expect(_text(FieldKind.shared), 'Shared');
    expect(_text(FieldKind.asn), 'ASN 42');
    expect(_text(FieldKind.pages), '3 pages');
  });

  test('the title and tags have their own place', () {
    expect(_text(FieldKind.title), isNull);
    expect(_text(FieldKind.tags), isNull);
  });

  test('each type of custom field', () {
    expect(_text(FieldKind.customField, 10), 'Note: Hello');
    expect(_text(FieldKind.customField, 11), 'Site: https://example.com/a');
    expect(_text(FieldKind.customField, 12), 'Due: Mar 1, 2026');
    expect(_text(FieldKind.customField, 13), 'Paid: No');
    expect(_text(FieldKind.customField, 14), 'Count: 1,234');
    expect(_text(FieldKind.customField, 15), 'Rate: 0.5');
    expect(_text(FieldKind.customField, 16), 'Amount: €12.50');
    expect(_text(FieldKind.customField, 17), 'Links: 2 documents');
    expect(_text(FieldKind.customField, 18), 'Status: Open');
    expect(_text(FieldKind.customField, 19), 'Text: A longer text');
    expect(_text(FieldKind.customField, 20), 'Odd: as it is');
  });

  test('money without a currency has that of the field', () {
    final document = _document.copyWith(
      customFields: const [CustomFieldValue(16, '7.00')],
    );
    expect(
      _texts.text(const DisplayField(FieldKind.customField, 16), document),
      r'Amount: $7.00',
    );
  });

  test('every type of the server is known', () {
    final types = readSchema('DataTypeEnum')['enum']! as List<Object?>;
    expect(types, hasLength(CustomFieldType.values.length));
    for (final type in types) {
      expect(
        CustomFieldType.parse(type! as String),
        isNotNull,
        reason: '$type',
      );
    }
  });

  test('what is empty or not known is nothing', () {
    final bare = DocumentSummary(
      id: 8,
      title: 'Bare',
      created: DateTime(2026),
      modified: DateTime.utc(2026),
      added: DateTime.utc(2026),
      correspondentId: 99,
      shared: false,
      noteCount: 0,
      customFields: const [
        CustomFieldValue(10, null),
        CustomFieldValue(10, ''),
        CustomFieldValue(17, []),
        CustomFieldValue(30, 'unknown field'),
      ],
    );
    for (final kind in FieldKind.values) {
      if (kind == FieldKind.created || kind == FieldKind.added) continue;
      expect(
        _texts.text(DisplayField(kind, 10), bare),
        isNull,
        reason: kind.name,
      );
    }
    expect(
      _texts.text(const DisplayField(FieldKind.customField, 17), bare),
      isNull,
    );
    expect(
      _texts.text(const DisplayField(FieldKind.customField, 30), bare),
      isNull,
    );
  });

  test('details join the fields that have something, in order', () {
    expect(
      _texts.details(const [
        DisplayField(FieldKind.title),
        DisplayField(FieldKind.asn),
        DisplayField(FieldKind.tags),
        DisplayField(FieldKind.correspondent),
        DisplayField(FieldKind.customField, 99),
      ], _document),
      'ASN 42 · Northwind',
    );
    expect(
      _texts.details(const [DisplayField(FieldKind.title)], _document),
      isNull,
    );
  });
}
