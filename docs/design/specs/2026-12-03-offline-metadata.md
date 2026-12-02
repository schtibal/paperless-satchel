# Metadata kept for use offline

Issue: [#61](https://github.com/schtibal/paperless-satchel/issues/61).
Plan: [offline metadata](../plans/2026-12-03-offline-metadata.md).
Findings: [offline metadata](../findings/2026-12-03-offline-metadata.md).
Continues [accounts and storage](2026-11-29-accounts-storage.md), [correspondents](2026-12-01-correspondents.md)
and [tags page](2026-12-02-tags-page.md). The account database is now version 6.

## Why

Without a connection, the browser and the details of a document show nothing, although the app has seen the
documents before. With a connection, every page waits for the server before it shows anything.

## What it must do

The issue lists it: saving, showing, what works offline, removing, the database and the tests. Below are the
decisions it left to the spec, and those made while writing.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| Logging out keeps what is saved, with the database. Removing the account deletes it | Deleting it at logout | As decided for correspondents in #55. The database is encrypted |
| A document keeps what the app shows, and what it needs to order and look up: ID, title, created, added, modified, correspondent, tags and document type | Everything, with `content` | The text is large, and nothing shows it |
| Storage paths, custom fields, notes and owners are not kept | Keeping them now | Nothing shows them. Later, with the features that do |
| Correspondents, tags and document types are kept when they are retrieved: by ID for the documents that arrive, and whole when their page opens | All of them at the start | Few are needed at a time. The pages of correspondents and tags retrieve the whole list already |
| Every document that is retrieved is kept, with no limit. It does not count towards the size of the cache (#47) | A limit | A row is a few hundred bytes. The cache of #47 is for files |
| **One place:** the API client hands every successful answer to a request with `GET` to a recorder of the account, which saves what it holds of `documents/`, `correspondents/`, `tags/` and `document_types/`, and removes what it proves gone | Each repository saves its own | A new feature that requests these cannot leave it out. The repositories of correspondents and tags no longer save |
| After documents are saved, the recorder requests the correspondents, tags and document types that they refer to and that are not saved yet, 100 IDs at a time, in the background | Leaving it to the pages that show names | A document whose names were never shown would be offline without them |
| Saving is awaited before the answer is returned, so that a repository reads what it has just received. A failure to save is swallowed, and the answer is returned | Saving in the background | A list that is read right after a page must have it |
| A record with a field that cannot be read is not saved at all | Saving what can be read | The repository refuses the answer, and half of it would be saved |
| Each row keeps when the request that saved it was sent. An answer to an earlier request does not replace it. A document is not replaced by one with an older `modified` either | Comparing only `modified` | Correspondents, tags and types have no such field |
| Only the fields in an answer are written. A record that is not saved yet, and lacks what a row needs (a name, for correspondents, tags and types), is not saved | Writing empty values | An answer with `fields` must not delete the rest |
| **Removing**, only when it is certain: | | |
| - a request with `id__in` that leaves out an ID: that one is gone, or hidden from the user | | The server leaves out what the user may not see |
| - a page of all documents in the app's order (`-added,-id`, no filter): saved documents between its first and last that it does not have. The first page also covers all before it, the last all after it | Only a whole list of documents | A page is a contiguous part of the order at the time of the request. Waiting for all pages would remove almost nothing |
| - a whole list of correspondents or tags, as before, but only rows saved before the attempt that completed began | | A row saved meanwhile by another request is newer than the list. A list that is read twice must still remove what only the first attempt saw |
| - the answer "not found" to a record's own address | | |
| Times in new columns are microseconds since 1970 in UTC, as integers | ISO text | Text with and without fractions of a second does not sort |
| **Showing documents:** the browser shows the saved documents of its query at once, in the server's order, and requests the first page in the background. A list with search text shows nothing saved | Waiting for the server | Searching the text offline is not included in the issue |
| The browser waits at most one second for the database. Then it asks the server as if nothing were saved | Waiting for it | A slow or failing database must not keep the documents from the server |
| A page that arrives replaces the saved documents between its first and last. The first page also replaces all before it, the last all after it. The rest stays | Replacing the whole list with the first page | The place is kept, and the documents further down are there at once |
| The next page is requested when the end of the documents that the server has confirmed comes near, not the end of the list | At the end of the list | The saved documents further down are refreshed as the user scrolls |
| A filtered list removes documents only from what it shows. Only a page of all documents removes them from the database | Removing from the database for filtered lists too | A document missing from a filtered page may have only changed its correspondent or tag |
| Until the first page has arrived, no further page is requested and no "more" is shown | | |
| A failed refresh leaves what is shown, and a line below the list says so with **Retry**. Without a connection it says that the saved documents may be incomplete | A message in place of the list | As on the correspondents page |
| **Connection back:** a request that failed for lack of a connection is tried again after 10 seconds, then 20, 40 and 80, and then every 2 minutes, while the page is open | A package that watches the network | The network can be there while the server is not. No new package or permission |
| Names that could not be retrieved for lack of a connection are asked for again with the next documents. After other failures, they are not, as before | Asking only once | They appear once the connection is back |
| The details of a document also show its correspondent, document type and tags, from the device first | Title and date only | They are kept for that. Done when asks for the details offline |

## Not included

As in the issue. Also: documents found by a search, after a restart offline; lists of saved views; refreshing
the correspondents and tags pages on a timer while they show a whole list.

## Later

- Storage paths and custom fields, with the features that show them.
- Removing saved documents that have not been seen for a long time.
- Documents whose `added` date was changed on the server: the removal of a page assumes that it does not change.

## Done when

As in the issue. The phone is left for the user. iOS stays unverified while its CI jobs are paused.
