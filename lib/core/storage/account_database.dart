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

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// What belongs to one account.
///
/// Holds data that exists nowhere else. When the schema changes, raise
/// [schemaVersion], add a step, and save the schema in drift_schemas/.
@DriftDatabase(
  tables: [Owners, Settings, CachedFiles, Correspondents, KnownTags],
)
class AccountDatabase extends _$AccountDatabase {
  AccountDatabase(super.executor, {required this.accountId});

  static const currentVersion = 5;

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
