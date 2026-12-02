# Plan: metadata kept for use offline

Issue: [#61](https://github.com/schtibal/paperless-satchel/issues/61).
Spec: [offline metadata](../specs/2026-12-03-offline-metadata.md).

One pull request. No new packages. For each step: tests with empty stubs, seen failing for the expected reason,
then the code.

1. **Database version 6.** Tables `documents` and `document_types`; a column `retrieved` in `correspondents` and
   `tags`, by rebuilding them as in version 5. Saved schema `drift_schemas/account_v6.sql`, and a migration test
   that keeps the data of every version.
2. **Recorder.** `core/metadata/answer_recorder.dart` and `record_columns.dart`: saves the records of an answer,
   with the rules of the spec for partial and late answers, `id__in`, pages of all documents and "not found".
   Requests the related records that are missing.
3. **API client.** `ApiClient` takes an `onAnswer`, called for every answer to `get`, awaited, and its errors
   swallowed. `apiClientProvider` gives it the recorder of the account, whose database may fail to open.
4. **Repositories.** Correspondents and tags stop saving; their whole lists remove only rows saved before the
   list. `DocumentsRepository.saved(query)` reads the saved documents in the server's order. `DocumentSummary`
   gets `added` and `documentTypeId`, and the DTO asks for them. `NamesRepository` reads tags and types from the
   device first.
5. **Retry.** `shared/reconnect.dart`: tries again after 10, 20, 40, 80 seconds, then every 2 minutes. Used by
   `DocumentsNotifier` and `WholeListNotifier`.
6. **Documents notifier.** Saved documents first, the first page in the background, pages merged by their range
   (`domain/merge_page.dart`), `confirmed`, `refreshing` and `refreshError` in `DocumentsList`, and `refresh()`.
7. **Browser.** Asks for more when the end of what is confirmed comes near. A `ListNotice` below the list after
   a failed refresh.
8. **Details.** `DocumentInfo` shows correspondent, document type and tags.
9. **Names.** Tags from the device first; IDs that failed are asked for again.
10. **Contract tests.** `document_types/` with `id__in`; a document's `added`, `correspondent`, `tags` and
    `document_type` with `fields`.
11. **By hand.** Emulator with a disposable server: network off after a restart, on again. Screenshots.
12. **Records.** Findings, README.

Test support: `test/support/recording_client.dart` (a client that saves, as the app's does) and
`planned_timer.dart` (retries that fire when a test says). The saved API schema gains `DocumentType` and
`PaginatedDocumentTypeList`.

## Tests

- Recorder: whole list, page, single record, related records; partial and late answers; `id__in` left out;
  page ranges; "not found"; a failing database; two accounts.
- Migration from every saved version, with its data.
- Notifier and widgets: saved first then refreshed in place; offline; connection back; nothing saved yet; a page
  merged in the middle; more requested near the end of what is confirmed.

## Risks

- The migration must keep correspondents and tags.
- Two writers of the same rows: the recorder must be the only one.
- Reading thousands of documents when the browser opens. Drift reads in its own isolate.
- Widget tests with timers that stay pending: the retry must be cancelled when the page closes.
