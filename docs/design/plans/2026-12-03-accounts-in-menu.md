# Plan: the accounts icon in the menu

Issue: [#59](https://github.com/schtibal/paperless-satchel/issues/59).
Spec: [accounts in menu](../specs/2026-12-03-accounts-in-menu.md).

One pull request. No new packages, no new text. The tests come first and are seen failing.

1. **Icon.** `account_menu.dart`: `showAccountList` opens the list from a given context.
   `AccountMenuButton` takes an optional `onPressed` that replaces opening it directly.
2. **Panel.** `side_panel.dart`: `AccountMenuButton` at the end of the header row, with an optional
   `onAccounts`. The wide panel passes nothing.
3. **Narrow menu.** `menu_overlay.dart`: `onAccounts` closes the menu, then opens the list from the
   root navigator's context, which stays when the menu is gone.
4. **Browser.** `documents_page.dart`: the icon goes.
5. **Tests.** `home_page_test.dart` with the real routes: the icon in the panel and the narrow menu,
   the menu closed when the list opens, the panel left open, back closes the list, switching
   accounts, no icon in the browser, right to left, twice the text size in the pseudo-locale at
   320 x 568, order for screen readers. Existing tests that found the icon in the browser look in
   the menu instead. Login and storage error tests stay as they are.
6. **Records.** Findings, link from the navigation spec, README of the records, screenshots.

## Risks

- The context of the narrow menu is gone once it closes, so the list must open from one that stays.
