import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/storage/migrations.dart';
import 'package:paperless_satchel/core/storage/settings_table.dart';

part 'app_database.g.dart';

@DataClassName('AccountRow')
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get serverUrl => text()();
  TextColumn get username => text()();

  /// Set while the account's secrets and files are being deleted.
  BoolColumn get removing => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {serverUrl, username},
  ];
}

/// What belongs to the app and not to one account.
///
/// Holds data that exists nowhere else. When the schema changes, raise
/// [schemaVersion], add a step, and save the schema in drift_schemas/.
@DriftDatabase(tables: [Accounts, Settings])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  static const currentVersion = 1;

  @override
  int get schemaVersion => currentVersion;

  Map<int, MigrationStep> get steps => const {};

  @override
  MigrationStrategy get migration => keepData(this, steps: steps);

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
