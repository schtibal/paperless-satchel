# Plan: encrypted cached files

Issue: [#48](https://github.com/schtibal/paperless-satchel/issues/48).
Spec: [encrypted cached files](../specs/2026-12-01-encrypted-files.md).

One pull request. No new packages, no migration: the marker of kept files is a setting of the app. For each
step: tests with empty stubs, seen failing for the expected reason, then the code.

1. **File.** `lib/core/storage/encrypted_file.dart`: write and read a file with key and name, in an isolate.
   `database_opener.dart` shares how it applies a key. Tests: round trip, empty and large; no readable
   bytes; changed bytes, cut off, wrong key, other name, gone; errors hold no key or content.
2. **Cache.** `FileCache` gets the key, and gives contents instead of files. Repositories, providers,
   `thumbnail.dart` (`Image.memory`), `document_viewer.dart` and `pdf_view.dart` (`PdfViewer.data`) follow.
   Tests: nothing readable in the folder; damaged and swapped files count as not cached.
   A rule in `test/support/source_rules.dart`: nothing in `lib/` writes files as they are.
3. **Prompts.** `lib/core/lock/auth_prompts.dart`: whether a prompt shows, shared by the lock and step 4,
   so that a prompt that hides the app does not lock it.
   The texts of prompts move to `lib/core/lock/auth_texts.dart`, because keys need them without a page.
4. **Protected keys.** `lib/core/storage/protected_key_store.dart`: the second namespace. Tests with a fake
   channel: options, errors without details.
5. **Accounts.** `lib/core/accounts/account_files.dart`, taken out of `account_store.dart`: keys, folders,
   kept files. Tests: key made once, gone with logout and removal; update from unencrypted files, of all
   accounts; lost key; keep, login, cancelled at both ends, interrupted at each step.
6. **Menu.** "Log out and keep files" in `account_menu.dart`, only where available. Texts, layout tests.
7. **Devices.** `integration_test/storage_test.dart` checks a cached file with the real library, and
   `pdf_test.dart` draws from memory.
8. **Checks by hand.** Throwaway emulator with a PIN: update from `main` with cached files, offline after a
   restart, keep, log in, cancel both, screen lock removed, a file changed by hand, scrolling, a large
   document. Windows build.
9. **Records.** Findings, README, the records this changes.

## Risks

- Reading through an isolate may be slow for many thumbnails. Measured on the emulator.
- A file that is being read cannot be deleted on Windows. As before, the next start tries again.
- The plugin's protected storage may stay broken after the screen lock was removed. Its reset is tried.
- Real hardware keys behave differently from those of an emulator. For the phone test.
