# The accounts icon in the menu

Issue: [#59](https://github.com/schtibal/paperless-satchel/issues/59).
Plan: [accounts in menu](../plans/2026-12-03-accounts-in-menu.md).
Findings: [accounts in menu](../findings/2026-12-03-accounts-in-menu.md).
Changes a decision of [navigation](2026-11-30-navigation.md): the account menu was at the top right
of the browser.

## Why

The list of accounts could only be reached from the browser, and the browser's bar also holds the
search and the choice of views, which leaves little room in a narrow window.

## What it must do

- The header of the menu has the accounts icon at its end: hide the menu, the app's name, then
  accounts. Right to left, the order is mirrored.
- The browser no longer has the icon. Its bar keeps the search and the choice of views.
- The icon opens the same list of accounts, with the same actions: switch, add, log out and remove.
- In a narrow window, opening the list closes the menu first. In a wide window the panel stays as
  the user left it.
- The system's back action closes the list.
- The login page and the storage error page keep the icon in their bar, as they have no menu.
- With twice the text size and in the pseudo-locale, the icon stays in place and in reach; the
  app's name wraps.
- Screen readers meet hide the menu, the app's name, accounts, then the entries.

Not included: changes to the list of accounts, and showing the current account in the menu.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| In a narrow window the menu closes, then the list opens from the root navigator | The list over the open menu | Closed or after an account change, the menu would be in the way |
| The icon keeps its own widget, with an optional action before it opens the list | A second button in the menu | One place for the icon, its label and the rule that it is not there without accounts |

## Done when

Widget tests cover the icon in the menu in both layouts, opening the list, switching accounts, and
the pages that keep the icon, and a user can do the same on an Android phone held upright and on a
tablet emulator.
