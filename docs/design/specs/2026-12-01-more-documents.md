# More documents while scrolling

Issue: [#54](https://github.com/schtibal/paperless-satchel/issues/54).
Plan: [more documents](../plans/2026-12-01-more-documents.md).
Findings: [more documents](../findings/2026-12-01-more-documents.md).
Changes decisions of [document views](2026-12-01-document-views.md): how names are kept, and what a name
that is not known yet looks like.

## Why

The browser shows the first 50 documents. The others cannot be reached.

## What it must do

The issue lists it. It holds for the documents of a correspondent too. Below are the decisions it left open.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The next page is fetched when less than three windows are left below. This is checked after scrolling, and after every change of the list or the window | At the last document | A fling covers a window in a fraction of a second. The check after a change fills a large window, and goes on when a page held nothing new |
| Pages of 50, as before | Larger ones after the first | Pages are numbered, so they must have one size |
| Documents are ordered by `-added,-id`: the last added first | The server's default, `-created`; `-added` alone | `added` is a full timestamp, and `created` only a date, so documents of one day have no fixed order and could be missed between pages. An import can give documents the same time, so the ID decides between them |
| The date that is shown is still the date of the document | The time it was added | Not part of this issue. Dates in the browser are therefore not always in order |
| A document that is there already is left out, and stays where it is | Moving it, or taking the newer version | The list would move under the finger |
| A page that is not found counts as the end. The first page is the exception | An error | Documents were deleted in the meantime |
| **A document that a deletion moved to a page already fetched is missed until the list is loaded again.** This can wait | Comparing the server's count, and fetching earlier pages again | It needs a deletion by someone else while the user scrolls. Documents that were deleted or changed stay in the list in the same way; loading it again belongs to a refresh, which is not included |
| After a failure, only the button fetches | Trying again when the user scrolls | As the issue says |
| The indicator and the message are the last thing in the list, and scroll with it | Below the list | As the issue says. Nothing covers the documents |
| A row for the indicator is there as long as there are more pages | Only while fetching | The end does not jump. The indicator itself moves only while a page is being fetched |
| Names are asked for page by page, and only those not asked for before. One request after another | Those of the whole list again for each page | With thousands of documents that would be dozens of requests for each page |
| A name that is not known yet is told apart from one that is hidden, for each name | For each kind | Otherwise the rows of a new page would grow when their names arrive |
| Names that could not be loaded are left out until the list is loaded again | With the next page | Rows above would grow, and the list would move |
| The list says itself where its rows are | Flutter's list for rows of different heights | That one adds up all heights above, for each row and frame. See the findings |
| Pages are kept in memory while the browser is open, which it is below the viewer and the other pages of the menu | On the device | Reading the list offline is not included |

## Not included

As in the issue. Noticing documents that were deleted, changed or moved on the server.

## Done when

As in the issue.
