# Plan: main navigation and document layout

Issue: [#44](https://github.com/schtibal/paperless-satchel/issues/44).
Spec: [navigation](../specs/2026-11-30-navigation.md).
Changed later: the menu in narrow windows, by [narrow menu](2026-12-01-narrow-menu.md).

One pull request. No new packages. For each step: write the tests, with empty stubs so that they
compile; run them and see each fail for the expected reason; only then write the code.

1. **Documents.** `lib/features/documents/presentation/documents_provider.dart`: the first page of
   an account. Cancelled when nobody looks any more.
   `documents_state.dart` shows loading and errors for browser and viewer.
   Tests: result, error without a retry of its own, cancel.
2. **Layout.** `lib/shared/window_layout.dart`: wide or narrow, whether the panel is shown, and the
   button that shows it. Shared, because the pages of several features need it.
3. **Menu.** `lib/features/home/presentation`: `menu_entry.dart` (the entries), `bottom_menu.dart`
   with the calculation of the cut-off as a function of its own, `side_panel.dart`, and
   `home_page.dart`, which puts them around the page.
   Tests: cut-off at many widths, scrolling, selection, sliding, reduced motion, hiding and showing.
4. **Browser.** `documents_page.dart`: list, grid, and the other states. `paper.dart`: the
   placeholder, in the proportions of A4.
5. **Viewer.** `document_page.dart` and `document_info.dart`: toolbar, placeholder, info.
6. **Routes.** A `ShellRoute` around the pages of an account. Adding an account lies above the whole
   shell, on the root navigator, so that navigator gets a provider. Account menu and info sheet open
   on it too, so that the router can close them when the account changes.
   Tests with the real routes: open, close, back, unknown pages and documents, account change with a
   document and a sheet open, and changing the layout.
7. **Whole app.** `test/app_test.dart` and `integration_test/login_test.dart` expect the browser.
8. **Layouts.** Every page in `testLayouts`.
9. **Records.** Findings, README of the records, screenshots from a phone and a tablet emulator with
   made-up documents.

## Risks

- `ShellRoute` has a navigator of its own. The router closes dialogs on the root navigator only, so
  anything that opens on the inner one could survive an account change. Tested in step 6.
- Changing the layout moves the inner navigator in the tree. It must keep its pages.
