# Thumbnails and their cache

Issue: [#46](https://github.com/schtibal/paperless-satchel/issues/46).
Plan: [thumbnails](../plans/2026-12-01-thumbnails.md).
Findings: [thumbnails](../findings/2026-12-01-thumbnails.md).
Changed by [encrypted cached files](2026-12-01-encrypted-files.md): files are encrypted, and can be kept at logout.

## Why

People recognize a document by its first page. Thumbnails must not be downloaded each time they
are shown, and the cache that keeps them will later keep documents too.

## What it must do

- **Show** the thumbnail of each document in the list and in the grid, in the place of the
  placeholder. The placeholder stays while there is none, and the size never changes.
- **Download** only for documents on or near the screen, at most four at a time for an account.
  What is scrolled away is cancelled. A failure affects only its own thumbnail.
- **Cache:** a thumbnail in the cache is shown without a request, also after a restart. When
  `modified` of the document differs from the manifest, the cached one is shown until the new one
  has arrived, and stays if that fails.
- **Folder:** the cache folder that the system has for the app, on Android and iOS. On Windows
  `%LOCALAPPDATA%`, in the app's own folder. Each account has a folder of its own.
- **Manifest:** a table in the encrypted account database, with one entry for each kind of file and
  document: kind, document ID, `modified` of the document at the time, when it was downloaded (UTC),
  and the name of the file.
- **Logging out** deletes the account's files and entries. **Removing** an account does too. The
  text below "Log out" in the account menu says so.

## When something is wrong

| Situation | Behavior |
|---|---|
| The system has deleted files | Their entries count as not cached |
| A file has no entry, such as after an interrupted download | Deleted when the cache is next opened |
| The server does not answer with an image | Not stored |
| A file cannot be decoded | The placeholder |
| Files cannot be deleted at logout or removal, such as because one is in use | The logout or removal goes on. They are deleted at the next start |
| A download ends during a logout | Not stored |

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The manifest is a table in the account database | A JSON file next to the files | Encrypted, migrated, and changed in transactions. References to cached files are kept there |
| `kind` is part of the key | A table for each kind of file | Documents can be added without a change to existing entries |
| A new random file name for each download, and the entry is written after the file | Overwriting a file | An entry never refers to half a file, and Flutter's image cache sees another file |
| The store of accounts opens and closes the cache with the database | A cache that lives on its own | Nothing can be written once logging out has begun |
| Timestamps as UTC text | Drift's seconds | The server has microseconds, and equality decides |
| `modified` decides | `ETag`, with a request for each | No request for what is cached |
| A running download is cancelled too when it is scrolled away | Only those that wait | One rule, and thumbnails are small |
| Scaled to fit the placeholder | Cropped | Receipts stay recognizable |
| No encryption yet | Encrypting now | [#48](https://github.com/schtibal/paperless-satchel/issues/48), with its key behind local authentication |

## Known limits

- Reprocessing a document on the server does not change `modified`, so a thumbnail that changes only
  by this is not downloaded again. See the findings.
- Changing a title changes `modified`, and the thumbnail is downloaded once more.
- Thumbnails are not encrypted. Whoever can read the app's private storage can see them. On Windows,
  that includes other programs of the same user.

## Not included

Caching documents, a size limit ([#47](https://github.com/schtibal/paperless-satchel/issues/47)),
encryption (#48), thumbnails in the viewer, reading the list offline, and keeping files at logout.

## Done when

Thumbnails from a test server show in both layouts, show again after a restart without another
download, are replaced when the document changes, and come back after the system's cache is cleared.
iOS stays unverified while its CI jobs are paused.
