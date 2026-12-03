@Tags(['contract'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/http_client.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/dashboard/data/statistics_repository.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/data/field_names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/field_names.dart';
import 'package:paperless_satchel/features/documents/presentation/field_texts.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_views_repository.dart';
import 'package:paperless_satchel/features/saved_views/domain/display_field.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../tools/src/seed_data.dart';
import 'support/server.dart';

/// Reads only, as the reader, whose documents no other test changes.
void main() {
  final httpClient = createHttpClient();
  tearDownAll(httpClient.close);

  late ApiClient client;
  late AccountDatabase database;
  late List<DocumentSummary> documents;

  setUpAll(() async {
    client = ApiClient(
      serverUrl: serverUrl,
      httpClient: httpClient,
      token: readerApi.token,
    );
    final page = await DocumentsRepository(client).page(1, pageSize: 100);
    documents = page.items;
  });

  setUp(() {
    database = AccountDatabase(NativeDatabase.memory(), accountId: 'a');
    addTearDown(database.close);
  });

  DocumentSummary named(String title) =>
      documents.singleWhere((document) => document.title == title);

  test('documents have the fields that views can show', () {
    final bill = named('Electricity bill January');
    expect(bill.asn, 1001);
    expect(bill.noteCount, 1);
    expect(bill.pageCount, 1);
    expect(bill.shared, isFalse);
    expect(bill.customFields.map((value) => value.value), [
      'EUR84.20',
      '2026-02-01',
      true,
    ]);
    final contract = named('Electricity contract');
    expect(contract.pageCount, 5);
    expect(contract.storagePathId, isNotNull);
    expect(contract.customFields, isEmpty);
  });

  test('the names of fields come from the server', () async {
    final names = await FieldNamesRepository(
      client: client,
      database: database,
    ).fetch();
    expect(names.storagePaths.values, contains('By year'));
    expect(names.documentTypes.values, contains('Invoice'));
    expect(
      {for (final field in names.customFields.values) field.name: field.type},
      {
        'Amount': CustomFieldType.monetary,
        'Due': CustomFieldType.date,
        'Paid': CustomFieldType.boolean,
      },
    );
    // The reader may not see users.
    expect(names.users, isEmpty);
  });

  test('custom fields are shown as the web app shows them', () async {
    final names = await FieldNamesRepository(
      client: client,
      database: database,
    ).fetch();
    final texts = FieldTexts(
      l10n: AppLocalizationsEn(),
      material: const DefaultMaterialLocalizations(),
      locale: 'en_US',
      names: names,
      correspondents: const {},
    );
    final bill = named('Electricity bill January');
    expect(
      [
        for (final value in bill.customFields)
          texts.text(DisplayField(FieldKind.customField, value.fieldId), bill),
      ],
      ['Amount: €84.20', 'Due: Feb 1, 2026', 'Paid: Yes'],
    );
  });

  test('the user has a name and permissions', () async {
    final (_, user) = await SavedViewsRepository(
      client: client,
      database: database,
    ).fetchSettings();
    expect(user.displayName, 'reader');
    expect(user.may('view_document'), isTrue);
    expect(user.may('view_user'), isFalse);
  });

  test('statistics count the documents that the user may see', () async {
    final statistics = await StatisticsRepository(
      client: client,
      database: database,
    ).fetch();
    expect(statistics, isNotNull);
    expect(statistics!.documentsTotal, readerDocumentCount);
    expect(statistics.documentsTotal, documents.length);
    expect(
      statistics.fileTypes.fold(0, (sum, type) => sum + type.count),
      statistics.documentsTotal,
    );
    expect(statistics.currentAsn, 1002);
    expect(statistics.inboxTags, hasLength(1));
    expect(
      statistics.documentsInbox,
      documents
          .where((d) => d.tagIds.contains(statistics.inboxTags.single))
          .length,
    );
  });
}
