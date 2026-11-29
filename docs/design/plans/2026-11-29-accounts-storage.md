# Plan: accounts and storage

Issue: [#18](https://github.com/schtibal/paperless-satchel/issues/18).
Spec: [accounts and storage](../specs/2026-11-29-accounts-storage.md).

Each step starts with a failing test.

1. **Backup rules.** `AndroidManifest.xml`, `res/xml/data_extraction_rules.xml` (Android
   12 and later) and `res/xml/full_backup_content.xml` (before). Test:
   `test/platform/backup_rules_test.dart`.
2. **Packages.** `drift`, `sqlite3` (`source: sqlcipher` under `hooks`),
   `flutter_secure_storage`, `path_provider`, `path`, `flutter_riverpod`, `equatable`; for
   development `drift_dev` and `build_runner`. Commit `pubspec.lock`.
   `tools/setup.dart` runs code generation, and `tools/doctor.dart` checks for generated
   code and, on Windows, ATL. Update `docs/tools.md` and `CONTRIBUTING.md`.
3. **Accounts.** `lib/core/accounts/account.dart`: `Account` (ID, server address,
   username) and `AccountSecrets` (token, database key), whose `toString` hides its values.
   Server addresses are normalized, so that one server is not added twice.
4. **Secrets.** `lib/core/storage/secret_store.dart`: an interface, and an implementation
   with `flutter_secure_storage` that sets the options in the spec. A test with
   `FakeMethodChannel` checks those options. Fake:
   `test/support/fake_secret_store.dart`, which can also fail.
5. **Folders.** `lib/core/storage/app_directories.dart`, and a fake that uses a temporary
   folder.
6. **Databases.** In `lib/core/storage`: `app_database.dart` (accounts, selected account,
   settings), `account_database.dart` (owner, settings), `database_opener.dart`
   (encryption check, key; never deletes) and `database_errors.dart`. Tests use the real
   library and files.
7. **Migrations.** `migrations.dart`. The schema of version 1 is saved as SQL in
   `drift_schemas/`, so that a test can create an old database without generated code. A
   test fails when a schema differs from the saved one. A test-only version 2 proves the
   mechanism before the first real change: data survives, a failure rolls back, and a
   newer schema is refused.
8. **Account store.** `lib/core/accounts/account_store.dart`: add, list, select, log
   out, remove, and finishing an interrupted removal at start. Adding writes the secrets,
   then the row. Operations run one at a time. Tests interrupt adding and removing at each step.
9. **Providers.** `accountStoreProvider`, which owns the app database,
   `accountsNotifierProvider`, and `accountDatabaseProvider` by account ID. Logging out and
   removing close its database first.
   `main.dart` gets a `ProviderScope`.
10. **iOS backup.** A small native call excludes the database folder from backups, with a
    Dart test of the call. Only the paused iOS jobs, run by hand, can compile it.
11. **On an emulator.** `integration_test/storage_test.dart` with real secure storage:
    add, restart the store, log out, remove. Run by hand, not in CI. Check the backup
    rules with `adb shell bmgr`.

Tests that the issue asks for, in steps 6, 8 and 9: one account's database does not open
with another's key; a file does not open without its key and does not start with the plain
SQLite header; after removal, no file and no secret of that account remains.
After logout, no token remains and the settings do.

## Risks

- A migration mistake loses data that cannot be fetched again. Every version has a test.
- `flutter test` must load SQLCipher on Windows and on Linux in CI. Check this first in
  step 2, because the other steps depend on it.
- The download adds an outside service to CI. If it fails often, cache it.
- `integration_test/storage_test.dart` deletes accounts in the app it runs in. Use a
  disposable emulator.
- Open files cannot be deleted on Windows, so tests there show a database that was not
  closed.
