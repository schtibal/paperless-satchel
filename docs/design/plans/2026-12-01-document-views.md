# Plan: views of the document browser

Issue: [#56](https://github.com/schtibal/paperless-satchel/issues/56).
Spec: [document views](../specs/2026-12-01-document-views.md).

One pull request. No new packages, no migration. For each step: tests with empty stubs, seen failing
for the expected reason, then the code.

1. **Documents.** `correspondent` and `tags` in `DocumentSummaryDto`, `correspondentId` and `tagIds` in
   `DocumentSummary`.
2. **Names.** `correspondent_dto.dart`, `tag_dto.dart` and `names_repository.dart` in `data/`,
   `document_tag.dart` in `domain/`, `names_provider.dart` in `presentation/`. `Correspondent` and `Tag`
   in the saved schema. Tests: no request without IDs, batches, hidden names, colors that cannot be
   read, one kind that fails, cancelling.
3. **Choice.** `documents_view.dart` in `domain/`: the views, how they are stored, the default.
   `documents_view_provider.dart`: loads and saves. Tests with a real store: each orientation, restart,
   removed account, storage that fails.
4. **Places.** `document_places.dart`: where each document is in a view, and which is at an offset.
   Plain computation, tested without widgets.
5. **Widgets.** `document_items.dart` (row, compact row, card), `tag_line.dart`,
   `document_names.dart`, `text_size.dart`,
   `documents_view_button.dart`, `documents_browser.dart` (scrolling and keeping the place), and
   `documents_page.dart`. Tests: each view at each width and orientation, choosing, the place, names
   late, missing and failed, no thumbnails in List, no second request, layouts, screen reader labels.
6. **Contract test.** Correspondent and tags of documents, with their names and colors, and a name that
   is hidden from the reader.
7. **Checks by hand.** Throwaway phone and tablet emulators (Windows was only built), with a disposable server.
   Screenshots.
8. **Records.** Findings, README, link from the spec of #44.

## Risks

- Computed heights must hold for large text and other scripts, or text is cut off.
- Keeping the place must not fight the user's own scrolling.
