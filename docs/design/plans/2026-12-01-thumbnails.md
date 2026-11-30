# Plan: thumbnails and their cache

Issue: [#46](https://github.com/schtibal/paperless-satchel/issues/46).
Spec: [thumbnails](../specs/2026-12-01-thumbnails.md).

One pull request. No new packages. For each step: tests with empty stubs, seen failing for the
expected reason, then the code.

1. **Manifest.** Table `cached_files` in `account_database.dart`, version 2, with a migration in plain
   SQL so that a later change of the table does not change it. Schema in `drift_schemas/`.
   Tests: a version 1 database keeps its settings and owner; its schema equals that of a new one.
2. **Cache.** `lib/core/storage/file_cache.dart`: find, save, clean, clear, close, one at a time.
   Tests: save and find after reopening, replacing, another kind, missing file, file without an entry,
   failed write, after closing.
3. **Accounts.** `AppDirectories.cache`. `AccountStore.cache`, and deleting at logout, removal and
   start. `fileCacheProvider`. Tests: two accounts, logout, removal, leftovers, files in use.
4. **Network.** `ApiResponse.bytes`, `ApiClient.getFile`. `lib/core/network/request_slots.dart`: so many
   at a time, with cancelling.
5. **Documents.** `modified` in DTO and entity. `thumbnails_repository.dart`: cached, then new.
   `thumbnail_provider.dart`. Tests: no request when cached, changed, failed, cancelled, not an image.
6. **Widgets.** `thumbnail.dart`, in list and grid. Tests: loading, shown, failed, in both layouts.
   `paper.dart` paints its border above the picture, which covered it on some sides. The text below
   "Log out" said that data stays.
7. **Contract test.** The app's client downloads a thumbnail, and the list has `modified`, which changes
   with the document.
8. **Checks by hand.** A disposable test server, from throwaway phone and tablet emulators: both layouts,
   restart, changed document, cleared cache, logout. The Windows app. Screenshots.
9. **Records.** Findings, README, `CONTRIBUTING.md` (where Windows keeps the cache).

## Risks

- Windows does not delete files that are open. Deleting is tried again later, and never fails a logout.
- The migration is the first of a database that people have. It is tested with the saved schema.
