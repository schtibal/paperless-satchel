# Views of the document browser

Issue [#56](https://github.com/schtibal/paperless-satchel/issues/56).
Spec: [document views](../specs/2026-12-01-document-views.md). Measured on a disposable test server,
paperless-ngx 3.5.1, with `curl` and the contract tests, and on Android emulators (API 37, phone and
tablet) with a debug build.

## The server

- `tags/?id__in=2,3` and `correspondents/?id__in=1,2` answer with those IDs only. Unknown IDs are left
  out without an error.
- **An empty `id__in=` answers with everything**, so the app sends no request without IDs.
- 3000 IDs in one address were accepted. A proxy in front of a server may allow less, so the app
  asks for 100 at a time.
- A document holds the IDs of a correspondent and tags that its reader may not see. Their names are
  left out of the lists, so the app shows nothing for them.
- A tag below another is in the list by itself as well as in `children` of its parent.
- `fields` has no effect on tags: each has all its fields.
- A color that is not one, such as `blue`, is refused when a tag is created.

## Flutter

- Japanese and Arabic titles make a line higher than its style says, because their fonts have other
  metrics. With computed row heights and a text size of 3.2, Compact overflowed by 5 and 6 pixels
  on the tablet. `StrutStyle` with `forceStrutHeight` keeps the height. The fonts of widget tests do
  not show this, so the test checks that it is set.
- The overflow was not found by searching the device's log for it. It was seen in a screenshot.
- A `ListView` with its own controller is not scrolled by a tap on the status bar of iOS. A
  `PrimaryScrollController` around the `Scaffold` brings that back. Seen in a widget test that sends
  the message of iOS.
- Riverpod says that the stored choice is loading for as long as the database needs. In widget tests with real
  files, `pumpAndSettle` does not end before that.

## Checked by hand

On emulators: the three views, upright and on its side; a choice for each orientation, after a restart
and after logging out and in again; the place after changing the view, with 12 documents; dark theme;
twice the text size at 320 x 568; text size 3.2 with Japanese and Arabic titles. `adb shell settings put
system user_rotation` did not turn the phone emulator, `cmd window user-rotation lock` did.
The phone emulator ended by itself during the checks, for an unknown reason. The last ones, with
text size 3.2, were made on the tablet only.

Deliberate faults in the code were caught by the tests, except one: the place in the first document
was kept when the view changed. A test for it was added, and catches it.

## Not tested

- A real phone, a real server, and iOS.
- The Windows app was built, but not run.
- A screen reader. Labels were read from the accessibility tree.
- More than 100 tags or correspondents on a real server, and thousands of documents.
- Keeping the choice through an app update, apart from installing a new build over the old one.
- The contract tests for names were written after the code, so they were not seen failing.
