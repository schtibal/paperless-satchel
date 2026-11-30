# Main navigation and document layout

Issue [#44](https://github.com/schtibal/paperless-satchel/issues/44). With go_router 18.1.4,
`material_ui` 1.11.1 and Riverpod 3.5.0, in widget tests and on Android emulators: a phone
(411 wide) and a tablet (1280 x 800).

## go_router

- A `ShellRoute` keeps the pages inside it when the layout changes and its navigator moves in the
  tree. A `GlobalKey` around it made no difference, so there is none.
- A menu that opens on the inner navigator does not cover the whole window, and stays open when the
  account changes. With `useRootNavigator`, it covers the window and is closed. Seen by taking that
  out: the tests of the account menu failed.
- A route inside the shell with the root navigator as `parentNavigatorKey` lies above the shell, and
  going back leads to the page it was opened from.

## Flutter

- `AnimationController.animateTo(0)` ends with the status `completed`, not `dismissed`. Look at the
  value to know whether something is gone.
- Reading the theme with the `context` that the `itemBuilder` of a `GridView` gets left the old
  colors when the device turned dark. With a widget of its own for each item they change. Seen on the
  tablet emulator, then in a test. The cause was not looked into.
- In a widget test, set the size of the window and its padding before pumping, and look for what
  ends at the bottom by its text. The last `InkWell` is that of a button in the app bar.

## Checked by hand

With a fake server and made-up documents: login, browser, opening and closing a document, info, the
back key with info open, hiding and showing the panel, the last menu entry, turning the phone with
a document open, the tablet upright, and dark theme. `integration_test/login_test.dart` and
`smoke_test.dart` pass on the phone emulator.

## Not tested

- A real phone or tablet, a real server, iOS, and a screen reader.
- How the sliding menu looks. Its movement is checked in a widget test only.
- A foldable, a window that is resized by dragging, and Windows.
- More than 80 documents. The browser only shows the first 50 of the server.
