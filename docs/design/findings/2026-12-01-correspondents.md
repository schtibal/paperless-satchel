# Correspondents page

Issue [#55](https://github.com/schtibal/paperless-satchel/issues/55).
Spec: [correspondents](../specs/2026-12-01-correspondents.md). Measured on a disposable test server,
paperless-ngx 3.5.1 with SQLite, with a script and the contract tests, and on Android emulators (API 37,
phone and tablet) with a debug build.

## The server

- `last_correspondence` is there only with `last_correspondence=true`. It is null without documents,
  although the schema says that it is never null.
- **Ordering by `last_correspondence` without that parameter is answered 500.**
- `document_count,name` and `last_correspondence,name` work, also with `-` before the first.
- `id` is not a field to order by. Alone, it is ignored without an error, and the order is by name. So
  is an unknown field.
- Names are compared byte by byte: upper case before lower case, and `É`, `Ø` and `Ł` after `z`. On SQLite,
  that is. Another database may differ.
- Ascending by date, those without one come first, and descending last. On SQLite, as above.
- `name__icontains=muller` does not find `Müller`, and `MÜL` does not find `Müller`: outside of ASCII,
  SQLite ignores neither diacritics nor case.
- With 328 correspondents, 325 of them without documents, no page order lost or repeated any, in pages of 7
  and of 50. That does not prove that the order of equal values is fixed.
- `fields` has no effect. A page after the last is answered 404. A page size of 100000 is accepted.
- With 2028 correspondents, on the same computer: 25 in 15 ms, 250 in 21 ms, 1000 in 45 ms. 250 are 47 kB.
- `documents/?correspondent__id=` with an unknown ID finds nothing. **Without an ID, it finds all.**

## Flutter

- `ScrollPosition.correctBy` in `didUpdateWidget` moves a list without ending a drag or a fling.
- The actions of `AlertDialog` do not scroll. At 320 x 568 with twice the text size and the keyboard open,
  they left 17 pixels for the fields. Seen on the emulator. A widget test shows it only with the status bar
  of a phone as well. The filter is now a `Dialog` that scrolls as a whole.
- Errors of futures that are awaited together with `.wait` come as a `ParallelWaitError`.

## Tests

Seen failing before the code: folding and arranging, migration and saved schema, repository, state,
widgets, routes and names. Not seen failing first: the contract tests (the repository was there), the layouts
of the documents of a correspondent, and two that guard what was there (another account starts at its
documents, and the state before it is started). Three expectations of the state tests were wrong and were
corrected. 25 deliberate faults in the code were all caught. One of them, leaving out
`last_correspondence`, was also caught by three contract tests.
The test for the filter above the keyboard passed at first, because it lacked the status bar. With it, it fails
when the buttons are put back below the part that scrolls.

## Checked by hand

On emulators, with 603 correspondents:

- Phone: the list; sorting by date; filtering `muller`; documents of one, the viewer, and back, with the same
  rows in the same place; the list and the filter in flight mode after a restart, with the message, and trying
  again afterwards; 320 x 568 with twice the text size in the dark theme, with the filter and the keyboard.
- Tablet: the list and sorting by count; documents of one; back by button and by the system, also after
  scrolling; scrolled to the end.

On the first try on the tablet the app was gone after the login. The log has no error of the app, but
shows that Android was ending processes for lack of memory. With 4 GB for the emulator it did not happen
again. That it was the memory is likely, not proven.

## Not tested

- A real phone, a real server, another database than SQLite, and iOS.
- The Windows app was built, but not run.
- A screen reader. Labels were read from the accessibility tree.
- The indicator while the rest loads was not seen on a device: the server answered too fast.
- Logging out and removing an account on a device. Tests cover that the login ends, and that removing deletes
  the database.
- More than 603 correspondents in the app.
