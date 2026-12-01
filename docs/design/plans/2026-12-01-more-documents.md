# Plan: more documents while scrolling

Issue: [#54](https://github.com/schtibal/paperless-satchel/issues/54).
Spec: [more documents](../specs/2026-12-01-more-documents.md).

One pull request. No new packages, no migration. For each step: tests with empty stubs, seen failing
for the expected reason, then the code.

1. **State.** `documents_provider.dart` becomes `documents_notifier.dart`: `DocumentsList` (documents, whether
   there are more, whether a page is being fetched, why the last one failed) and `DocumentsNotifier` (first page,
   `fetchMore`, `retryMore`). First without a change of behavior, with the existing tests. Tests: one page at a
   time, none twice, the end, a page that is gone, shifted pages, failure and retry, cancelling, logging out.
2. **Order.** `ordering` in `documents_repository.dart`.
3. **Names.** `names_provider.dart` follows the list, and asks for new names only. `document_names.dart`:
   absent means on the way, null means none. Tests: a second page, nothing new, failures, pages that arrive
   during a request.
4. **Places.** `document_rows.dart`: a sliver for rows of different heights, which takes its offsets from
   `RowPlaces`. Measured against Flutter's own with 10 000 rows. Tests: the same rows in the same places as
   Flutter's.
5. **Widgets.** `documents_browser.dart` with slivers, and the check for the end. `documents_footer.dart`: the
   indicator, or the message with the button. `fake_documents_server.dart` for tests: pages, as the server
   answers them. Tests: all views, large windows, the end, failure and retry, shifted pages, the place, the
   viewer and menu and back, turning, thousands of documents, layouts, screen reader labels.
6. **Contract tests.** Several pages, the order by the time they were added, a page after the last.
7. **Checks by hand.** Throwaway phone and tablet emulators with a disposable server and thousands of
   documents. Screenshots. Windows is built. Frame times on a device were left out: emulators say little about them.
8. **Records.** Findings, README, a link from the spec of #56.

## Risks

- Rows that are added must not end a drag or a fling.
- A check for the end while the list is laid out must not change it.
- An indicator that cannot be seen must not keep the device busy.
