# Accounts and storage

Issue: [#18](https://github.com/schtibal/paperless-satchel/issues/18).
Plan: [accounts and storage](../plans/2026-11-29-accounts-storage.md).
Findings: [storage packages](../findings/2026-11-29-storage-packages.md).
Changed by [thumbnails](2026-12-01-thumbnails.md): logging out also deletes cached files.
Changed by [encrypted cached files](2026-12-01-encrypted-files.md): they can be kept, and secure storage also
holds their keys.
Changed by [correspondents](2026-12-01-correspondents.md): the database also keeps correspondents.

## Why

Every later feature reads the data of one account and sends its token. Mixing two
accounts, or leaving a token behind after logout, must be impossible by design. Server
addresses, settings and references to cached documents must survive app updates.

## What it must do

- Add, switch between, log out of and remove accounts. Adding the same server and user again
  replaces the token and keeps the account's data.
- Keep tokens and database keys in secure storage only. They do not appear in a
  database, in `toString`, in errors or in logs.
- Keep an encrypted **app database**: the accounts with their server addresses and
  usernames, which one is selected, and display settings of the app.
- Keep an encrypted **account database** for each account: its display settings and,
  later, references to documents cached on the device. Opened only through a provider.
- **Keep the contents of both through app updates.** Every schema change has a migration
  and a test with data from each earlier version. It never deletes user data, or
  references to files that are still on the device.
- **Logout** deletes the account's token, and any other login secret that comes later, and
  closes its database. The server address, username, settings, database and its key stay. Logging in again is all that is needed.
- **Removing an account** deletes everything: mark it as being removed, close its database,
  delete its secrets, then its files, then its row. An interrupted removal is finished at
  the next start.
- A database opens only for an account with a token.
- Keep secrets and databases out of device backups and device transfers.

## When something is wrong

| Situation | Behavior |
|---|---|
| Secure storage cannot be read | An error the user can retry. Nothing is deleted |
| An account's token is missing | As after logout: the user logs in again. Its database and settings stay |
| A database does not open: wrong or missing key, or corrupt | An error. The file stays until the user chooses to reset it. A lost key cannot be recovered |
| An account database belongs to another account | An error. Nothing is deleted |
| A schema newer than the app | An error that asks for an app update. Nothing is changed |
| A migration fails | Rolled back, and an error. The old data stays |
| Any other database error, such as a full disk | An error. Nothing is deleted |
| The library has no encryption | An error before anything is written |
| A database file without an account | Left alone, unless its removal had started |
| Secrets from an earlier install (the iOS keychain outlives the app) | Deleted at start, only when there are no database files at all |

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| SQLCipher from `sqlite3` 3.x, with `source: sqlcipher` | `sqlcipher_flutter_libs` | It is obsolete and no longer does anything |
| SQLCipher | SQLite3 Multiple Ciphers | Already decided, and still supported. Drift's guide now describes the other, which also works in browsers; the app does not need that |
| Check at run time, in release builds too, that the library encrypts | `assert` | A plain SQLite ignores the key and would write readable data |
| A random 256-bit key, given to SQLCipher as a raw key | A passphrase | Nothing for a user to remember, and no slow key derivation |
| Schema changes are migrated, in a transaction | Deleting and rebuilding | Server addresses, settings and references to cached documents must not be lost |
| Nothing is deleted to recover from an error | Recreating a database that does not open | It holds data that the server does not have |
| A database for the app and one for each account | Server addresses in the account databases only | Accounts can be listed without opening every database. Separate files keep accounts apart |
| Secure storage holds only tokens and keys | Holding the account list too | Addresses and settings belong in a database, where they can be migrated |
| Account IDs and file names are random | Derived from server and user | File names reveal nothing |
| Logout and removal are separate | Logout deletes the account | Logging out must not lose the server address or settings |
| Delete the secrets before the files | The reverse | An interrupted removal leaves only unreadable data |
| `resetOnError: false` on Android | The default, `true` | It would delete all tokens and keys after one read error |
| iOS keychain entries only on this device | The default | They do not move to another device with a backup |
| Databases in the application support folder | The cache folder | The system may delete the cache folder. On iOS this needs a little native code to keep them out of backups |
| The whole app opted out of Android backup and transfer | Excluding single files | Keys do not move to another device, so a copied database could not be opened. A new file cannot be forgotten |
| In `lib/core` | A feature | Every feature needs it, and features may not import each other's `data/` |

## Consequences

- The server remains the truth for documents. The databases also hold data that exists
  only on the device.
- Saved schemas of every released version stay in the repository, for migration tests.
- A new device starts empty: server addresses and settings are not transferred.
- Building or testing downloads SQLCipher once, checked against hashes in the package.
- A fresh clone needs code generation, so `tools/setup.dart` must run it.
- Windows development needs the C++ ATL component of Visual Studio.

- After logout, the encrypted database and its key are still on the device. Without the key,
  the database could not be read after the next login.
- Cached document files, when they come: if they can be secured behind on-device
  authentication, such as biometrics, an option at logout lets the user keep them. Their
  key then needs that authentication, which `flutter_secure_storage` offers on Android and
  iOS (read, not tried). A device without a screen lock cannot offer the option.

## Not included

Login screens, settings screens, resetting a database that does not open, server requests,
document tables, biometric lock, cached document files and their option at logout, and
moving accounts between devices.

## Done when

Two accounts can be kept apart, reopened after a restart, logged out without losing
settings, and removed without leaving data behind, and migrations keep existing data,
shown by tests with the real SQLCipher library. Secure storage and backup rules are also checked once on an Android emulator.
iOS stays unverified while its CI jobs are paused.
