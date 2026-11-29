# Storage packages

Issue [#18](https://github.com/schtibal/paperless-satchel/issues/18). "Read" means that it
comes from a package's documentation or source, and was not tried.

| Package | Version | Result |
|---|---|---|
| `sqlcipher_flutter_libs` | 0.7.0+eol | Obsolete. Does nothing (read) |
| `sqlite3` | 3.9.2 | Bundles SQLite through a build hook. `source: sqlcipher` selects SQLCipher |
| `flutter_secure_storage` | 11.2.0 | Android API 24 or later (read) |
| `drift` | 2.35.4 | Uses `sqlite3` 3.x |

## SQLCipher

- `flutter test` on Windows loads SQLCipher with the hook setting alone. With plain SQLite,
  `test/core/storage/sqlcipher_test.dart` failed in four of five cases, as it should: the
  key was accepted and ignored, and the file was readable.
- The hook downloads a library from the package's GitHub releases, and compares it with a
  SHA-256 hash in the package. There are SQLCipher builds for Android, iOS devices and
  simulators, Windows, Linux and macOS. It may contain an older SQLite than the default
  one, and links OpenSSL on Windows, Linux and Android (read).
- A wrong key gives "not a database", the same as a damaged file. SQLite cannot tell them
  apart.
- SQLCipher writes its own errors to the standard error output. Those seen held no key.
- `SqliteException.toString()` contains the failing statement (read). For `PRAGMA key` that
  would be the key, so that exception is replaced.

## Drift

- The schema version is set after all migration callbacks (read). An interruption in
  between would run a migration twice, so the app sets it inside the transaction.
- An error thrown while opening in a background isolate arrives inside two
  `DriftRemoteException`s, one for each way.

## Riverpod

- A provider that watched `selectAsync` still returned the result from before a change
  when read directly afterwards: the logged-out error, after logging in again. `select`
  does not.

## Secure storage

- On Android, `resetOnError` is `true` by default and deletes data after an error (read).
- On iOS, entries are readable only while the device is unlocked by default, and can be
  limited to this device (read).
- On Windows, building needs the C++ ATL libraries. The package's documentation says that
  Android backup can make its data unreadable (read).

## Builds

- Debug builds for Windows and Android succeeded. Each contains SQLCipher: `sqlcipher.dll`,
  and `libsqlcipher.so` for arm64, arm and x86_64.
- `path_provider_android` uses `jni` since 2.3.0. On Windows, the build looked for a Java
  virtual machine, found none, and left that library out, so **no JDK is needed**. Android
  builds need a JDK in any case, for Gradle.

## Android emulator, API 37

`integration_test/storage_test.dart` passed, with real secure storage and SQLCipher.

Backup was tried with `bmgr backupnow`, the local transport, and marker files in the folders
of the databases and the preferences:

| Build | Backup | Device transfer |
|---|---|---|
| No backup settings (control) | Reads the markers | Reads the markers |
| `allowBackup="false"` only | Refused | **Reads the markers** |
| With the rules | Refused | Reads no marker, and is rejected |

- `allowBackup="false"` does not stop device transfers, so the rules are needed. This app
  targets a recent Android version.
- The transfer was simulated with `is_device_transfer=true`. No second device was used.
- The controls ended with "Size quota exceeded", because a debug build unpacks over 100 MB.
  They show what was read for the backup, not a finished one.
- A stopped app that was never started is refused whatever its rules are. Start it first.
- The backup service stopped answering after several backups in a row. A reboot helped.

## Not tested

- Running the Windows build, and release builds.
- A Windows build on a computer with a JDK, where the `jni` library would be compiled.
- Using SQLCipher on iOS and macOS. Linux is covered by CI.
- Secure storage on Windows and iOS, and on a physical phone.
- Building for iOS with these packages, and the Swift code for backup exclusion.
- A transfer between two real devices, or to another platform.
- Android versions before 12, which use `full_backup_content.xml`.
