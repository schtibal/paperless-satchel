import 'package:drift/drift.dart';

import 'package:paperless_satchel/core/storage/database_errors.dart';

/// Changes a schema to the next version, keeping its data.
typedef MigrationStep = Future<void> Function(Migrator migrator);

/// Creates or migrates [database] in one transaction, so that a failure leaves
/// it as it was. [steps] has an entry for each version after the first, which
/// changes the version before.
///
/// Drift sets the version only after its callbacks. Here it is part of the
/// transaction, so that an interrupted migration is not run twice.
MigrationStrategy keepData(
  GeneratedDatabase database, {
  required Map<int, MigrationStep> steps,
  Future<void> Function()? afterCreate,
  Future<void> Function()? beforeOpen,
}) {
  Future<void> inTransaction(Future<void> Function() change, int version) {
    return database.transaction(() async {
      await change();
      await database.customStatement('PRAGMA user_version = $version');
    });
  }

  return MigrationStrategy(
    onCreate: (migrator) => inTransaction(() async {
      await migrator.createAll();
      await afterCreate?.call();
    }, database.schemaVersion),
    onUpgrade: (migrator, from, to) {
      if (from > to) throw const DatabaseTooNewException();
      return inTransaction(() async {
        for (var version = from + 1; version <= to; version++) {
          final step = steps[version];
          if (step == null) throw StateError('No migration to $version');
          await step(migrator);
        }
      }, to);
    },
    beforeOpen: (_) async => beforeOpen?.call(),
  );
}
