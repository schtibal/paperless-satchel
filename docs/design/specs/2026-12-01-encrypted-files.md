# Encrypted cached files

Issue: [#48](https://github.com/schtibal/paperless-satchel/issues/48).
Plan: [encrypted cached files](../plans/2026-12-01-encrypted-files.md).
Findings: [encrypted cached files](../findings/2026-12-01-encrypted-files.md).
Changes [thumbnails](2026-12-01-thumbnails.md), [document viewer](2026-12-01-document-viewer.md) and
[accounts and storage](2026-11-29-accounts-storage.md), which left cached files unencrypted and deleted
them at every logout.

## Why

Thumbnails and documents are kept as readable files. Whoever gets at the app's storage can read them.

## What it must do

- **Encrypt** every cached file of every kind, on every device, also without a screen lock.
- **Key:** random, 256 bits, one for each account. While the account is logged in, it is in secure storage,
  as the token is. It never appears in a database, a file, an error or a log.
- **Authenticate:** a file that was changed, damaged, or put in the place of another counts as not cached.
- **Write nothing unencrypted,** not even in a temporary file. The viewer gets documents from memory.
- **Update:** files cached by earlier versions are deleted at the first start, for all accounts.
- **Logging out** deletes the files and their key, unless the user chooses "Log out and keep files".
- **Keeping files** moves the key to storage that Android opens only after an authentication, with
  biometrics or the screen lock. This prompts. If it fails or is cancelled, the account stays logged in.
  The kept files cannot be read until the next login, which prompts to get the key back.
- **Offered** only on Android, with a screen lock.
- **Removing an account** deletes its keys, kept or not.

## When something is wrong

| Situation | Behavior |
|---|---|
| No key, such as a lost one, and files are there | The files are deleted. There is a new key |
| Secure storage cannot be read | An error, as before. Nothing is deleted |
| The prompt at the login fails or is cancelled | The login goes on. The kept files are deleted |
| The screen lock of the device is removed | Android destroys the protected key. Kept files are deleted at the next login. Files of accounts that are logged in are not affected |
| Keeping files again after that | The plugin starts anew, and prompts twice |
| Biometrics of the device change | Nothing. Whoever can unlock the device can unlock the key, as in the [lock](2026-12-01-biometric-lock.md) |
| Interrupted while logging out | The next start finishes it: without a token, there is no key in ordinary secure storage |

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The key is bound to an authentication for files kept at logout only | Bound whenever the lock is on | Decided by the user. It would prompt at every start, whatever the lock's slider says. Whoever can read the key while logged in can read the token too, and download the documents |
| | Only the app's own lock | Decided by the user. After a logout, nothing but the app's own check would protect the key |
| Each file is a small SQLCipher database | AES-GCM in pure Dart | About 16 MB/s on a desktop, where SQLCipher has about 200 with its check. See the findings |
| | `webcrypto` | Compiles BoringSSL, so every developer and CI job needs CMake. The build failed here |
| | One database for all files | The system deletes cached files one by one. Damage would lose all of them |
| The random name of a file is stored inside it, too | The content alone | A file cannot be put in the place of another |
| SQLCipher's integrity check before each read | Its errors alone | A change in the last page of a blob gave none. See the findings |
| A separate key | The database key | It can be moved and lost on its own |
| Files without a key are deleted when the app starts | A migration of the manifest | Works for accounts that are not opened, and for a lost key |
| `flutter_secure_storage` with a namespace of its own, asking for each operation, and resetting after an error | Own native code | It is there already. A lost key loses only cached files |
| Files are decrypted in a background isolate, as a whole | Piece by piece | The viewer held the document in memory while downloading anyway |
| A second entry in the account menu | A dialog at every logout | Logging out asks no question today |

## Known limits

- What is shown is in memory, unencrypted, also while the app is locked.
- A document must fit in memory while it is shown, and shortly twice while it is written or read.
- The names, sizes and times of files are visible, and say nothing about the documents.
- Before Android 11, the plugin does not accept the screen lock, so that keeping files needs biometrics.

## Not included

Keeping files on iOS and Windows, reading them while logged out
([#37](https://github.com/schtibal/paperless-satchel/issues/37)), a size limit
([#47](https://github.com/schtibal/paperless-satchel/issues/47)), and wiping memory.

## Done when

No cached file can be read without its key, shown by tests, and cached files can be used after unlocking on
a real Android phone. The phone is for a person with one. iOS stays unverified while its CI jobs are paused.
