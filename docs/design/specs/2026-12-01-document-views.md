# Views of the document browser

Issue: [#56](https://github.com/schtibal/paperless-satchel/issues/56).
Plan: [document views](../plans/2026-12-01-document-views.md).
Findings: [document views](../findings/2026-12-01-document-views.md).
Changes a decision of [navigation](2026-11-30-navigation.md): the width alone no longer decides how
the browser looks. Names also come from the device since [correspondents](2026-12-01-correspondents.md).
How names are kept, and shown while on the way, was changed by [more documents](2026-12-01-more-documents.md).

## Why

Some people find a document by its first page, others by who sent it. Today the width of the window
decides, and correspondents and tags are not shown at all.

## What it must do

- **Choosing:** an icon beside the account menu opens a choice of List, Compact and Thumbnails. The
  icon is that of the current view, the choice marks it, and screen readers hear its name. All three
  are there at every width.

| View | Shows |
|---|---|
| List | Title, below it the correspondent, below that the tags. Date on the right. No thumbnail |
| Compact | Small thumbnail, title, date. What a narrow window showed before |
| Thumbnails | Grid of cards with thumbnail, title, date. What a wide window showed before |

- **List:** the line of a missing correspondent or of missing tags is left out. Thumbnails are not
  downloaded.
- **Place:** after a change of view the document at the top of the window is at the top again, or in
  the first row of the grid. Near the end, it is as high as the view can scroll. The same when the
  window changes its size.
- **Remembering:** one choice for portrait and one for landscape, kept after a restart, an update and
  logging out. Without a choice: Compact below a width of 600, Thumbnails from 600. If the choice
  cannot be read, that applies. If it cannot be saved, it holds until the app is closed, and a message
  says that it was not saved.
- **Names:** documents do not wait for them, and a failure leaves them out. Correspondents and tags
  fail separately. A name that the user may not see is left out.
- **Requests:** changing the view fetches neither documents nor names.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| One choice for the app | One for each account | It is about the device |
| In the settings of the app database | In the account database | The same. It stays when accounts are removed. No migration |
| Portrait or landscape is that of the window | Of the device | With a split screen or on Windows, the window is what has to look right |
| The browser waits for the stored choice | Starting with the default | It would flash the other view, and start downloading thumbnails |
| Names are requested by ID, those on the list only, up to 100 in one request | All of them | There can be thousands, and the server cannot leave out their other fields |
| Names are requested in every view | Only in List | Changing the view then fetches nothing. It is two small requests for each load |
| Names are kept in memory with the list of documents, behind one provider for each kind | A table now | The list cannot be read offline, so saved names would not be seen. [#55](https://github.com/schtibal/paperless-satchel/issues/55) adds the table, and then feeds the same provider |
| Until names arrive, their lines are there and empty, in documents that have them | Lines that appear | The list would move under the finger |
| Tags have the color they have on the server, with black or white text, whichever has more contrast | The server's `text_color` | It does not promise enough contrast |
| Tags stay on one line, with the number of those that do not fit | Several lines | Rows keep similar heights |
| Lines have the height of their style in every script | That of the font in use | Japanese and Arabic lines are higher, and overflowed. See the findings |
| Rows have computed heights | Heights that follow from the content | The place of any document is known without building those above it, also with thousands of them ([#54](https://github.com/schtibal/paperless-satchel/issues/54)) |

## Not included

Sorting, filters, choosing the fields of a view, a view for each page of the menu, and reading names
offline.

## Done when

Widget tests cover the three views, choosing one, a view for each orientation and keeping it after a
restart. A contract test reads the correspondent and tags of documents. A user can do the same on an
Android phone and on a tablet emulator.
