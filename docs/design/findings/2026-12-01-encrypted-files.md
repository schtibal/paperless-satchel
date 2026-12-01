# Encrypted cached files

Issue [#48](https://github.com/schtibal/paperless-satchel/issues/48). sqlite3 3.9.2 with SQLCipher 4.20.0,
flutter_secure_storage 11.2.0, pdfrx 3.2.0, Flutter 3.50.1. "Read" means that it comes from a package's
source, and was not tried.

## Choosing the cipher

Compiled Dart on a Windows desktop, random data, one file for each content. SQLCipher opens, checks and
closes the file each time. A program outside the repository measured it, with one run for `cryptography`
and two for SQLCipher.

| Content | SQLCipher, write | SQLCipher, check and read | `cryptography` 2.9.0, AES-GCM in Dart, decrypt |
|---|---|---|---|
| 4 kB | 2.4 ms | 4.3 to 4.6 ms | 0.2 ms |
| 30 kB | 2.3 to 2.6 ms | 4.1 to 4.2 ms | 1.8 ms |
| 1 MB | 8 ms | 12 to 14 ms | 63 ms |
| 20 MB | 108 to 117 ms | 102 to 106 ms | 1275 ms |
| 111 MB | 0.63 to 0.65 s | 0.54 to 0.57 s | not measured |

- `webcrypto` 0.6.2 compiles BoringSSL with CMake. Its build failed on this computer. The cause was not
  looked into.
- Platform ciphers through `cryptography_flutter` were not measured. They do not cover Windows.
- A file is at least 8 kB. A thumbnail of 3 kB took 8 kB on the emulator.

## SQLCipher does not always report a changed file

**A change in the last page of a long blob gave no error.** The content came back with that page as zeros.
Found by a test that changes bytes all over a file, with contents of 9, 18.5 and 40 kB. Changes in all other
pages were errors, also with 100 bytes, where nothing is on an overflow page.

- It looks like the HMAC is checked and the page blanked, and that the error is lost on SQLite's direct way
  of reading overflow pages (`DIRECT_OVERFLOW_READ` is on). The cause was not followed into its source.
- `PRAGMA cipher_integrity_check` reported every one of these changes. The app runs it before each read. It
  is in the figures above.
- **The databases of the app are not checked this way.** Their texts are short, and a row that fits on its
  page is not affected. A long value in a database would be.

## flutter_secure_storage with an authentication, on Android

- With `requireBiometricsPerOperation`, reading and writing prompt, and deleting does not. The prompt accepts
  the PIN from Android 11 on (read). Before that, it needs biometrics (read).
- **With `resetOnError`, the plugin can report success after deleting everything,** and answer a read with
  "Data has been reset" (read). The app checks that a written key is there, and that a read one is a key.
- Removing the screen lock destroys the key. The next keeping of files, after a new PIN, failed at first
  inside the plugin, which deleted its namespace and **prompted a second time**. Then it worked, also after a
  restart. Tokens and database keys, which are in another namespace, were still there.
- Texts of the prompt are those of the first call in a process (read).

## PDFs from memory

- `PdfViewer.data` writes no file. It reads larger documents from the Dart list as needed (read).
- On the emulator, debug build: a made-up scan of 60 pages and 117 MB was written in 0.56 s, read in 0.56 s,
  and ready 0.6 s later. Dragging through 40 pages took 4.5 s.
- **Memory rose.** The test used 638 MB in the end, 898 MB at most, with two copies of the scan of its own.
  In the app, a document stays in memory once while it is open, and shortly twice while it is written or
  read. From a file, opening such a scan took 189 MB in total ([document viewer](2026-12-01-document-viewer.md)).
  The app itself was not measured.

## Thumbnails

On the emulator, debug build, 100 files one after another: 2.2 ms to read and 5 to 8 ms to write one of 3 or
60 kB. Scrolling there showed nothing unusual. That says little about a phone.

## Checked by hand

Phone emulator (API 37, PIN), debug build unless noted, disposable test server:

| What | Result |
|---|---|
| Update from the version before, with 11 thumbnails and a PDF in the cache, server not reachable | All deleted at the start |
| Files afterwards | None starts like a picture or a PDF |
| Document opened, closed, server unreachable, opened | Shown |
| Keep files, cancelled | Says that it did not work, still logged in |
| Keep files, restart, log in | Prompts. The same 12 files |
| Keep files, log in, cancelled | Logged in. The files are gone, and downloaded again |
| Keep files, screen lock removed, log in | No prompt. The files are gone, and downloaded again |
| No screen lock | Keeping is not offered |
| New PIN, keep files, restart, log in | Two prompts when keeping, then as above |
| One byte changed in each of 10 files, restart | All downloaded again |
| Lock set to On activate, keep files, log in | Not locked by the prompts |
| Files kept, account removed | No files, no key |
| Release build: document, keep files, log in, scrolling | As above |

`storage_test.dart` and `pdf_test.dart` pass there, `pdf_test.dart` on Windows too. The Windows debug build works.

## Not tested

- **A real Android phone,** which the issue asks for: hardware keys, a fingerprint or a face, and whether
  scrolling is smooth.
- Changed biometrics. Nothing is said to happen, as the key accepts the screen lock.
- Android before 37, and before 11 in particular.
- iOS: nothing was built or run. The app on Windows: login, cache and logout.
- Memory of the app with large documents, and a device with little memory.
- Two accounts with kept files on a device. Covered by tests.
- A contract test: nothing in the requests changed. They were not run.
