# The collapsible menu in narrow windows

Issue [#53](https://github.com/schtibal/paperless-satchel/issues/53).
Spec: [narrow menu](../specs/2026-12-01-narrow-menu.md). With go_router 18.1.4, in widget tests and
on an Android emulator (API 37, 411 wide, gesture navigation) with a fake server and made-up
documents.

## What was learned

- `showGeneralDialog` from the page around the shell opens above the shell. go_router then asks the
  root navigator about back first, so the menu closes before a document. Read in the source of
  go_router (`_findCurrentNavigators`), and seen in widget tests and on the emulator.
- While the menu is open on the first page, Flutter tells Android that the app handles back
  (`SystemNavigator.setFrameworkHandlesBack`), and takes that back when the menu closes. Seen in a
  widget test. On the emulator, the back key and the back gesture closed the menu, and the next back
  key left the app.
- `removeRoute` closes the menu without its animation when the window becomes wide. With a `pop`, the
  dimming was still there two frames later, over the wide window. Seen in a widget test.
- `find.bySemanticsLabel` still found the list behind the open menu. `find.semantics.byLabel`, which
  looks at the semantics tree, did not, and neither did the accessibility tree of the emulator.

## Checked by hand

On the emulator: opening the menu from the list and from the viewer, closing it with back and with a
tap beside it, choosing an entry, turning the device with the menu open and back again, dark theme,
and 320 x 568. `integration_test/login_test.dart` passes on it.

## Not tested

- A real phone, a real server, iOS, and Windows.
- A screen reader. Only labels and what is reachable were checked.
- How the sliding menu looks. Its movement is checked in a widget test only.
- A window that is resized by dragging, and a foldable.
