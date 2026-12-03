import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/storage/database_errors.dart';
import 'package:paperless_satchel/core/storage/migrations.dart';
import 'package:paperless_satchel/core/storage/settings_table.dart';

part 'account_database.g.dart';

/// One row, naming the account that the database belongs to.
@DataClassName('OwnerRow')
class Owners extends Table {
  TextColumn get accountId => text()();

  @override
  Set<Column<Object>> get primaryKey => {accountId};
}

/// A moment, kept as UTC text. Drift itself would keep only its seconds.
class UtcText extends TypeConverter<DateTime, String> {
  const UtcText();

  @override
  DateTime fromSql(String fromDb) => DateTime.parse(fromDb);

  @override
  String toSql(DateTime value) => value.toUtc().toIso8601String();
}

/// The manifest of the files that are cached on the device.
@DataClassName('CachedFileRow')
class CachedFiles extends Table {
  /// What the file is of the document.
  TextColumn get kind => text()();

  IntColumn get documentId => integer()();

  /// When the server last changed the document, as known at the download.
  TextColumn get modified => text().map(const UtcText())();

  TextColumn get downloaded => text().map(const UtcText())();

  /// In the folder of the account.
  TextColumn get fileName => text()();

  @override
  Set<Column<Object>> get primaryKey => {kind, documentId};
}

/// The correspondents that have been retrieved.
@DataClassName('CorrespondentRow')
class Correspondents extends Table {
  IntColumn get id => integer()();

  TextColumn get name => text()();

  IntColumn get documentCount => integer()();

  /// The date of the last document, such as 2026-01-15.
  TextColumn get lastDocument => text().nullable()();

  /// When the request was sent that saved it, see [SavedDocuments.retrieved].
  IntColumn get retrieved => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The tags that have been retrieved.
@DataClassName('TagRow')
class KnownTags extends Table {
  // Not the name of the class, which is also one of the tests.
  @override
  String get tableName => 'tags';

  IntColumn get id => integer()();

  TextColumn get name => text()();

  /// Opaque, as ARGB. Null if the server's is not understood.
  IntColumn get color => integer().nullable()();

  /// Null for those that were saved before version 5, until they are retrieved.
  IntColumn get documentCount => integer().nullable()();

  /// When the request was sent that saved it, see [SavedDocuments.retrieved].
  IntColumn get retrieved => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The documents that have been retrieved. What an answer had no field for is
/// null.
@DataClassName('DocumentRow')
class SavedDocuments extends Table {
  @override
  String get tableName => 'documents';

  IntColumn get id => integer()();

  TextColumn get title => text().nullable()();

  /// A date such as 2026-01-15.
  TextColumn get created => text().nullable()();

  /// Microseconds since 1970 in UTC, as all moments below.
  IntColumn get added => integer().nullable()();

  IntColumn get modified => integer().nullable()();

  IntColumn get correspondent => integer().nullable()();

  IntColumn get documentType => integer().nullable()();

  /// The IDs, separated by commas, such as `,4,9,`. Empty as `,`.
  TextColumn get tags => text().nullable()();

  IntColumn get storagePath => integer().nullable()();

  /// The ID of the user.
  IntColumn get owner => integer().nullable()();

  /// Whether the user shares it with others, as 1 or 0.
  IntColumn get shared => integer().nullable()();

  IntColumn get asn => integer().nullable()();

  IntColumn get pageCount => integer().nullable()();

  /// How many notes it has.
  IntColumn get notes => integer().nullable()();

  /// The values of its custom fields, as the server's JSON.
  TextColumn get customFields => text().nullable()();

  /// When the request was sent that saved it. An answer to a request sent
  /// earlier does not replace it. 0 for a row of before version 6.
  IntColumn get retrieved => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The document types that have been retrieved.
@DataClassName('DocumentTypeRow')
class DocumentTypes extends Table {
  IntColumn get id => integer()();

  TextColumn get name => text()();

  IntColumn get documentCount => integer().nullable()();

  /// See [SavedDocuments.retrieved].
  IntColumn get retrieved => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The saved views that the user can see, in the order of the server.
@DataClassName('SavedViewRow')
class SavedViews extends Table {
  IntColumn get id => integer()();

  /// Its place in the order of the server, from 0.
  IntColumn get position => integer()();

  /// The view as the server sent it, in JSON.
  TextColumn get definition => text()();

  /// How many documents it had when they were last counted.
  IntColumn get documentCount => integer().nullable()();

  /// The IDs of its documents in its order, as far as they were retrieved,
  /// separated by commas, such as `,4,9,`. Null if none were.
  TextColumn get documents => text().nullable()();

  /// See [SavedDocuments.retrieved].
  IntColumn get retrieved => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// What belongs to one account.
///
/// Holds data that exists nowhere else. When the schema changes, raise
/// [schemaVersion], add a step, and save the schema in drift_schemas/.
@DriftDatabase(
  tables: [
    Owners,
    Settings,
    CachedFiles,
    Correspondents,
    KnownTags,
    SavedDocuments,
    DocumentTypes,
    SavedViews,
  ],
)
class AccountDatabase extends _$AccountDatabase {
  AccountDatabase(super.executor, {required this.accountId});

  static const currentVersion = 8;

  final String accountId;

  @override
  int get schemaVersion => currentVersion;

  Map<int, MigrationStep> get steps => {
    // Not createTable, which would follow later changes of the table.
    2: (_) => customStatement(
      'CREATE TABLE "cached_files" ("kind" TEXT NOT NULL, '
      '"document_id" INTEGER NOT NULL, "modified" TEXT NOT NULL, '
      '"downloaded" TEXT NOT NULL, "file_name" TEXT NOT NULL, '
      'PRIMARY KEY ("kind", "document_id"))',
    ),
    3: (_) => customStatement(
      'CREATE TABLE "correspondents" ("id" INTEGER NOT NULL, '
      '"name" TEXT NOT NULL, "document_count" INTEGER NOT NULL, '
      '"last_document" TEXT NULL, PRIMARY KEY ("id"))',
    ),
    4: (_) => customStatement(
      'CREATE TABLE "tags" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, '
      '"color" INTEGER NULL, PRIMARY KEY ("id"))',
    ),
    // Not ADD COLUMN, which would leave a schema other than that of a new
    // database.
    5: (_) async {
      await customStatement('ALTER TABLE "tags" RENAME TO "tags_before"');
      await customStatement(
        'CREATE TABLE "tags" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, '
        '"color" INTEGER NULL, "document_count" INTEGER NULL, '
        'PRIMARY KEY ("id"))',
      );
      await customStatement(
        'INSERT INTO "tags" ("id", "name", "color") '
        'SELECT "id", "name", "color" FROM "tags_before"',
      );
      await customStatement('DROP TABLE "tags_before"');
    },
    6: (_) async {
      await customStatement(
        'ALTER TABLE "correspondents" RENAME TO "correspondents_before"',
      );
      await customStatement(
        'CREATE TABLE "correspondents" ("id" INTEGER NOT NULL, '
        '"name" TEXT NOT NULL, "document_count" INTEGER NOT NULL, '
        '"last_document" TEXT NULL, "retrieved" INTEGER NOT NULL, '
        'PRIMARY KEY ("id"))',
      );
      await customStatement(
        'INSERT INTO "correspondents" SELECT "id", "name", "document_count", '
        '"last_document", 0 FROM "correspondents_before"',
      );
      await customStatement('DROP TABLE "correspondents_before"');
      await customStatement('ALTER TABLE "tags" RENAME TO "tags_before"');
      await customStatement(
        'CREATE TABLE "tags" ("id" INTEGER NOT NULL, "name" TEXT NOT NULL, '
        '"color" INTEGER NULL, "document_count" INTEGER NULL, '
        '"retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"))',
      );
      await customStatement(
        'INSERT INTO "tags" SELECT "id", "name", "color", "document_count", 0 '
        'FROM "tags_before"',
      );
      await customStatement('DROP TABLE "tags_before"');
      await customStatement(
        'CREATE TABLE "documents" ("id" INTEGER NOT NULL, "title" TEXT NULL, '
        '"created" TEXT NULL, "added" INTEGER NULL, "modified" INTEGER NULL, '
        '"correspondent" INTEGER NULL, "document_type" INTEGER NULL, '
        '"tags" TEXT NULL, "retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"))',
      );
      await customStatement(
        'CREATE TABLE "document_types" ("id" INTEGER NOT NULL, '
        '"name" TEXT NOT NULL, "document_count" INTEGER NULL, '
        '"retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"))',
      );
    },
    7: (_) => customStatement(
      'CREATE TABLE "saved_views" ("id" INTEGER NOT NULL, '
      '"position" INTEGER NOT NULL, "definition" TEXT NOT NULL, '
      '"document_count" INTEGER NULL, "documents" TEXT NULL, '
      '"retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"))',
    ),
    8: (_) async {
      await customStatement(
        'ALTER TABLE "documents" RENAME TO "documents_before"',
      );
      await customStatement(
        'CREATE TABLE "documents" ("id" INTEGER NOT NULL, "title" TEXT NULL, '
        '"created" TEXT NULL, "added" INTEGER NULL, "modified" INTEGER NULL, '
        '"correspondent" INTEGER NULL, "document_type" INTEGER NULL, '
        '"tags" TEXT NULL, "storage_path" INTEGER NULL, "owner" INTEGER NULL, '
        '"shared" INTEGER NULL, "asn" INTEGER NULL, "page_count" INTEGER NULL, '
        '"notes" INTEGER NULL, "custom_fields" TEXT NULL, '
        '"retrieved" INTEGER NOT NULL, PRIMARY KEY ("id"))',
      );
      await customStatement(
        'INSERT INTO "documents" ("id", "title", "created", "added", '
        '"modified", "correspondent", "document_type", "tags", "retrieved") '
        'SELECT "id", "title", "created", "added", "modified", '
        '"correspondent", "document_type", "tags", "retrieved" '
        'FROM "documents_before"',
      );
      await customStatement('DROP TABLE "documents_before"');
    },
  };

  @override
  MigrationStrategy get migration => keepData(
    this,
    steps: steps,
    afterCreate: () =>
        into(owners).insert(OwnersCompanion.insert(accountId: accountId)),
    beforeOpen: () async {
      final owner = await select(owners).getSingleOrNull();
      if (owner?.accountId != accountId) {
        throw const WrongDatabaseOwnerException();
      }
    },
  );

  Future<String?> setting(String name) async {
    final query = select(settings)..where((row) => row.name.equals(name));
    return (await query.getSingleOrNull())?.value;
  }

  /// Saves a setting, or deletes it when [value] is null.
  Future<void> setSetting(String name, String? value) async {
    if (value == null) {
      await (delete(settings)..where((row) => row.name.equals(name))).go();
    } else {
      await into(settings).insertOnConflictUpdate(
        SettingsCompanion.insert(name: name, value: value),
      );
    }
  }
}
