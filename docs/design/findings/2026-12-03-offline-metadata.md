# Findings: metadata kept for use offline

Issue: [#61](https://github.com/schtibal/paperless-satchel/issues/61).
Spec: [offline metadata](../specs/2026-12-03-offline-metadata.md).
Plan: [offline metadata](../plans/2026-12-03-offline-metadata.md).

Measured against the disposable server (paperless-ngx 3.5.1, SQLite) with the contract tests, on a throwaway
Android emulator (API 37, Pixel 9 profile, 4 GB) with a profile build, and with unit tests on Windows.

## The server

Seen in `contract_test/metadata_test.dart`:

- `document_types/?id__in=` returns only the types asked for, and leaves out an ID that does not exist. As for
  tags and correspondents.
- An **empty** `id__in` returns all document types, as for tags. The app never sends one.
- `documents/?fields=` returns exactly the fields asked for. `added` is a moment with a time zone,
  `correspondent` and `document_type` are IDs, `tags` a list of IDs.
- `ordering=-added,-id` returns the documents by `added`, newest first, and by ID when two were added at the
  same moment.

Not tested: what the server does with a document whose `added` is changed. The removal of a page assumes that
it does not change.

## On the emulator

Steps: log in as `reader`, choose the list view, open the correspondents page, open the January bill and its
details. Then airplane mode on, Wi-Fi and data off, the app stopped and started again.

- The browser showed all saved documents at once, with correspondents and tags, and below them that the server
  cannot be reached and that there may be more.
- The details of the February bill showed its correspondent, document type and tags, although that document
  had never been opened: the recorder had requested its type when the list arrived.
- The January bill, opened before, showed its cached file. The February bill said that the server cannot be
  reached, as its file was never downloaded.
- The correspondents page showed what it had saved, with its own notice.
- With the network on again, the notice went away by itself after **62 seconds**. The page had been offline for
  a few minutes, so the delay between attempts had grown towards 80 seconds. Pull to refresh, and a refresh
  when the app comes back (#75), are the faster ways.

## Speed

A throwaway test on Windows, with an in-memory database in the same isolate:

| What | Time |
|---|---|
| Saving 5,000 documents, 50 at a time | 309 ms in all, about 3 ms a page |
| Reading 5,000 saved documents in order | 69 ms |
| Reading those of one tag | 20 ms |

The read happens once when the browser opens, not while scrolling. On a phone the database works in its own
isolate, but the rows are turned into documents on the main one. Not measured on a phone; with many thousands,
the first frame of the browser may be late.

## Surprises

- **Real storage in widget tests.** The client now waits for the recorder, whose database works in real time.
  Tests in fake time that settle right after a login waited for ever. Two tests in `test/app_test.dart` now wait
  for the documents first.
- **The database in widget tests.** Most widget tests never provide the account database. Waiting for it
  without a limit left the browser loading. The browser now waits at most one second for saved documents,
  which also keeps a slow database from delaying the server.
- **A record that cannot be read** was at first saved with what could be read. The repository then threw, and
  had saved half of the answer. A record with a field that cannot be read is now not saved at all.
- **A whole list that is read twice** (because it changed meanwhile) must not keep what only the first attempt
  saw. The cut-off for removing is when the attempt that completed began.
- `dart tools/test_server.dart test --reporter expanded` still printed the compact output, so the new file could
  not be seen in it. `run flutter test contract_test/metadata_test.dart -r expanded` showed it. Not looked into.
- One contract test, "documents say when they were modified, which a change changes", failed in one of three
  full runs and passed in the others. Not looked into.

## Tests seen failing first

The recorder (all 35, then 7 for unreadable fields), the answers of the client (3; 2 passed already and guard
behaviour), the provider wiring (2), the whole lists keeping rows saved meanwhile (2), the migration (all), saved
documents in the repository (6), the names repository (5) and DTO (2, for lack of the schema), `Reconnect` (7),
the retry of whole lists (2), the notifier (12; 3 passed already and guard behaviour), the page (9), the details
(2; the others guard behaviour), the names provider (2).

The new contract tests were not seen failing: they describe the server, not the app.

## Not tested

- A real Android phone: left for the user, as the issue asks.
- iOS, while its CI jobs are paused. Windows was not run.
- Two accounts on a device: only unit tests (each client saves in its own database).
- Thousands of documents on a phone.
