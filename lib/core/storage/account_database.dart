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

/// What belongs to one account.
///
/// Holds data that exists nowhere else. When the schema changes, raise
/// [schemaVersion], add a step, and save the schema in drift_schemas/.
@DriftDatabase(tables: [Owners, Settings])
class AccountDatabase extends _$AccountDatabase {
  AccountDatabase(super.executor, {required this.accountId});

  static const currentVersion = 1;

  final String accountId;

  @override
  int get schemaVersion => currentVersion;

  Map<int, MigrationStep> get steps => const {};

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
