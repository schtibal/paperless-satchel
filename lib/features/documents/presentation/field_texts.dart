import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/field_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/saved_views/domain/display_field.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Shows the fields of documents as text.
class FieldTexts {
  FieldTexts({
    required this.l10n,
    required this.material,
    required this.locale,
    required this.names,
    required this.correspondents,
  });

  /// With the languages of [context].
  factory FieldTexts.of(
    BuildContext context, {
    required FieldNames names,
    required Map<int, String?> correspondents,
  }) => FieldTexts(
    l10n: AppLocalizations.of(context),
    material: MaterialLocalizations.of(context),
    locale: Localizations.localeOf(context).toString(),
    names: names,
    correspondents: correspondents,
  );

  final AppLocalizations l10n;
  final MaterialLocalizations material;

  /// Such as `en_US`, for numbers and money.
  final String locale;

  final FieldNames names;

  /// The names of correspondents, by ID.
  final Map<int, String?> correspondents;

  /// [field] of [document], or null if it has nothing to show. Null for the
  /// title and tags, which have their own place.
  String? text(DisplayField field, DocumentSummary document) =>
      switch (field.kind) {
        FieldKind.title || FieldKind.tags => null,
        FieldKind.created => material.formatShortDate(document.created),
        FieldKind.added => material.formatShortDate(document.added.toLocal()),
        FieldKind.correspondent => correspondents[document.correspondentId],
        FieldKind.documentType => names.documentTypes[document.documentTypeId],
        FieldKind.storagePath => names.storagePaths[document.storagePathId],
        FieldKind.owner => names.users[document.ownerId],
        FieldKind.notes => switch (document.noteCount) {
          final count? when count > 0 => l10n.fieldNotes(count),
          _ => null,
        },
        FieldKind.shared => document.shared == true ? l10n.fieldShared : null,
        FieldKind.asn => switch (document.asn) {
          final asn? => l10n.fieldAsn(asn),
          null => null,
        },
        FieldKind.pages => switch (document.pageCount) {
          final count? => l10n.fieldPages(count),
          null => null,
        },
        FieldKind.customField => _custom(field.customFieldId, document),
      };

  /// What [fields] show of each document in the browser.
  ViewFields forBrowser(List<DisplayField> fields) => ViewFields(
    details: (document) => details(fields, document),
    showTags: fields.contains(const DisplayField(FieldKind.tags)),
  );

  /// The [fields] of [document] that have something to show, on one line.
  /// Null if none have.
  String? details(List<DisplayField> fields, DocumentSummary document) {
    final texts = [for (final field in fields) ?text(field, document)];
    return texts.isEmpty ? null : texts.join(' · ');
  }

  String? _custom(int? id, DocumentSummary document) {
    final definition = names.customFields[id];
    if (definition == null) return null;
    final value = document.customFields
        .where((value) => value.fieldId == id)
        .firstOrNull
        ?.value;
    final shown = _value(definition, value);
    return shown == null ? null : l10n.fieldNamed(definition.name, shown);
  }

  String? _value(CustomFieldDefinition definition, Object? value) {
    if (value == null || value == '' || (value is List && value.isEmpty)) {
      return null;
    }
    return switch ((definition.type, value)) {
      (CustomFieldType.boolean, final bool yes) =>
        yes ? l10n.fieldYes : l10n.fieldNo,
      (CustomFieldType.date, final String date) => switch (DateTime.tryParse(
        date,
      )) {
        final day? => material.formatShortDate(day),
        null => date,
      },
      (CustomFieldType.integer || CustomFieldType.float, final num number) =>
        NumberFormat.decimalPattern(locale).format(number),
      (CustomFieldType.monetary, final Object money) => _money(
        definition,
        '$money',
      ),
      (CustomFieldType.documentLink, final List<Object?> ids) =>
        l10n.fieldLinkedDocuments(ids.length),
      (CustomFieldType.select, final Object option) =>
        definition.options['$option'] ?? '$option',
      _ => '$value',
    };
  }

  /// Money as the server keeps it, such as `EUR12.50`, or without a currency
  /// for that of the field.
  String _money(CustomFieldDefinition definition, String money) {
    final code = RegExp('[A-Z]{3}').firstMatch(money)?.group(0);
    final amount = double.tryParse(money.replaceAll(RegExp('[A-Z]{3}'), ''));
    if (amount == null) return money;
    return NumberFormat.simpleCurrency(
      locale: locale,
      name: code ?? definition.currency,
    ).format(amount);
  }
}
