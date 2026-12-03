# The accounts icon in the menu

Issue [#59](https://github.com/schtibal/paperless-satchel/issues/59).
Spec: [accounts in menu](../specs/2026-12-03-accounts-in-menu.md). In widget tests, and on two Android
emulators (API 37, a phone 1080 x 2424 and a tablet 2560 x 1600, both lying flat as they start) against
the dev server with its made-up documents.

## What was learned

- Screen readers met the app's name before the button that hides the menu. The text merged into the
  node of the list around it, which is read before its children. Its own node puts it between the
  buttons. Seen in a widget test that walks the semantics tree in traversal order.
- The narrow menu's context is gone once the menu closes. The list opens from the root navigator's
  own context instead, which `Navigator.of` and `showModalBottomSheet` accept. Seen in widget tests and
  on the phone emulator.

## Checked by hand

On the phone emulator: the icon at the end of the menu's header, opening the list closes the menu, back
closes the list and leaves the browser without the menu, adding a second account, and switching between
them. On the tablet emulator: the icon in the panel, the list opens beside the panel, back closes the
list and the panel stays.

## Not tested

- A real phone, a real server, iOS, and Windows.
- A screen reader. The order was checked in the semantics tree only.
- Right to left, twice the text size and the pseudo-locale on a device. They are covered by widget
  tests only.
