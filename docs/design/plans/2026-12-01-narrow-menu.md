# Plan: the collapsible menu in narrow windows

Issue: [#53](https://github.com/schtibal/paperless-satchel/issues/53).
Spec: [narrow menu](../specs/2026-12-01-narrow-menu.md).

One pull request. No new packages. The tests come first, with stubs so that they compile, and are
seen failing.

1. **Layout.** `lib/shared/window_layout.dart`: the panel counts as hidden in a narrow window too.
   `MenuOpener`, an inherited widget, gives `ShowMenuButton` what it does in a narrow window, because
   `shared` does not know the menu. Tests: the button in both layouts, and that opening the menu
   leaves the choice for wide windows alone.
2. **Panel.** `side_panel.dart` gets `onHide`, as hiding means something else in each layout.
3. **Menu.** `lib/features/home/presentation/menu_overlay.dart`: opens the panel as a route on the
   root navigator, and removes it when the window becomes wide.
4. **Home page.** The same tree for both layouts, with no state of its own. `documentOpen` goes away.
   Tests with the real routes: the content has the whole window, opening from every page, closing in
   each way, back with a document open, account change, changing between narrow and wide, right to
   left, reduced motion, layouts, labels.
5. **Removed.** `bottom_menu.dart` and its test.
6. **Records.** Findings, links from the records of #44, README of the records, screenshots.

## Risks

- The menu must be closed before the router changes the page, or it would stay above the new one.
- The menu must not be left over when the window becomes wide while it opens or closes.
