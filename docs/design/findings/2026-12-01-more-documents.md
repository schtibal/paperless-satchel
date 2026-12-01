# More documents while scrolling

Issue [#54](https://github.com/schtibal/paperless-satchel/issues/54).
Spec: [more documents](../specs/2026-12-01-more-documents.md). Measured on disposable test servers,
paperless-ngx 3.5.1 with SQLite, with scripts and the contract tests, and on Android emulators (API 37,
phone and tablet) with a profile build.

## The server

- By default, documents are ordered by `-created` (`Document.Meta`). **Equal dates have no fixed order:** with
  13 documents of one day, no `ordering` gave the highest ID first, and `ordering=-created` the lowest.
- `ordering=-created,-id` and `-created,id` order equal dates by ID, in pages of 3, 5 and 100. For documents, `id`
  is a field to order by; for correspondents it is not.
- `added` is a full timestamp. A `PATCH` of it is answered 200 and changes nothing.
- `-added,-id`, which the browser uses, orders by it. With 13 documents whose time had been made equal in the database, it
  gave the highest ID first, and `-added,id` the lowest, in pages of 3, 5 and 100. That was a script; no contract test covers
  equal times, because the API cannot make them.
- A page after the last is answered 404 with `Invalid page.`
- A `PATCH` with a chunked body was answered 200 and changed nothing. With a content length it worked.

## Flutter

- `SliverVariedExtentList` adds up the heights above for each row that it lays out. At the end of 10 000 rows
  it asked for about 200 000 heights in each frame. In a debug test on a desktop, a frame took 1.0 ms with 1000 rows,
  2.1 ms with 10 000 and 3.2 ms with 20 000. With `DocumentRows` it took 0.7 to 1.0 ms for each. (The run with
  50 rows came first, and included warming up.)
- `SliverVariedExtentList` estimates the length of the list from the rows it has built: 30171 instead of 28059
  for 400 rows. `DocumentRows` knows it, so the distance to the end is exact.
- A `SliverToBoxAdapter` is built also when it cannot be seen, so its indicator would schedule frames all the time.
  `TickerMode` stops it.
- In Riverpod, cancelling a finished request does nothing, but the tests' fake client counts it as aborted.
  The fake server for documents counts only those that were not answered yet.

## Tests

For each step the tests were seen failing first, for the expected reason, except these, which passed or had no
stub to fail against: 4 of the state tests and 1 of the list tests, which guard what must not happen; the places of
`DocumentRows` and two tests of how it changes, where the stub was Flutter's own list; the tests in the whole app
(`documents_more_home_test.dart`), written after the code; and those contract tests that only
needed the repository. The two contract tests of the order were seen failing with `-created,-id`.

36 deliberate faults in the code were made. 35 were caught. The other one, an indicator that does not move
when it can be seen, is caught by a check that was added.

## Checked by hand

On emulators, with 3013 documents, three for each day. Most of this was done while the order was `-created,-id`:

- Phone: scrolled by flings to the last document in Compact. The indicator was seen at the end during hard flings, and
  the list went on. 156 MB of memory (PSS) after two thirds. One of the last documents opened and closed, at the same
  place; turned on its side and back, with the same first document. In flight mode the message at the end; nothing
  happened when the network came back; the button went on. List, with the names of further pages, also with twice
  the text size in the dark theme.
- Tablet: thumbnails to about document 250, and the message in flight mode.

Again with `-added,-id`: the phone in Compact to the last document, which was the first added, and on both the indicator (with
the server paused) and the message in flight mode.

## Not tested

- A real phone, a real server, another database than SQLite, and iOS.
- Frame times on a device. Scrolling was looked at in pictures only, while other work ran on the computer.
- Documents added or deleted on a real server while scrolling. Tests with a fake server cover it.
- A screen reader. Labels are tested in the semantics tree.
- The Windows app was built, but not run.
