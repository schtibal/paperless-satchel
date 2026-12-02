# Correspondents page

Issue: [#55](https://github.com/schtibal/paperless-satchel/issues/55).
Plan: [correspondents](../plans/2026-12-01-correspondents.md).
Findings: [correspondents](../findings/2026-12-01-correspondents.md).
Since [offline metadata](2026-12-03-offline-metadata.md), the recorder of the API client saves them, not the repository.
Changes a decision of [accounts and storage](2026-11-29-accounts-storage.md): the account database is
now version 3. Continues [document views](2026-12-01-document-views.md): names now also come from the
device. The name in the bar of the documents of a correspondent was replaced by
[search](2026-12-02-search.md).

## Why

Documents are often looked for by who sent them. The menu has an entry for that, with nothing behind it.

## What it must do

The issue lists it: the list, loading, cache, matching documents, filter and sort. Below are the
decisions it left open, and those made while writing.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The first request is in the chosen order, for two screens. Then the **whole** list is requested by name, 250 at a time, one request after another | Further pages in the chosen order | Counts and dates have equal values, which the server puts in no fixed order, so a correspondent could be missed between pages. By name, only equal names of different owners have none. The first ones arrive twice, which does not matter |
| Counts and dates have `name` as second order | `id` | The server ignores `id` |
| `last_correspondence=true` in every request | Only when sorting by date | Ordering by date without it is a server error |
| Nothing is deleted from the cache unless the pages held as many different correspondents as the server counted, and it counted the same on each page. Otherwise the list is requested once more; if that does not agree either, nothing is deleted, and the list counts as incomplete | Deleting whatever did not come | Something that moved to another page in the meantime would be deleted |
| Filter and sort are done by the device. Only the order is sent | Sending the name | The server does not ignore diacritics, and would leave out matches |
| Diacritics are ignored by a table in the app, for Latin, Greek and Cyrillic letters, and by removing combining marks | A package | It is one short file. Other scripts have marks that matter |
| Names are compared as folded text, then as written, then by ID | The order of the locale | Dart has none without a package. The same order is needed online and offline |
| The filter is a dialog with an Apply button, which scrolls as a whole | Filtering while typing | A fetch follows every change of the filter. This way, none starts for each letter |
| Sort keys and directions are in one menu | Two menus | One icon |
| Rows have one height, which follows from the text size | Heights that follow from the content | The place of every row is known |
| What arrives moves the list so that the first row stays of which at least half can be seen. If it is gone, the next one that is still there | Staying at an offset | The list would move under the finger |
| Changing filter or sort starts at the top | Keeping the place | There is no place to keep in another order |
| The list is for the open page. Another menu entry and back starts with no filter, sorted by name | Saving them | Not asked for |
| Documents of a correspondent are below the address of the correspondents | A filter in the document browser | Back goes to the list, which is still there with its place, filter and order |
| Whether the whole list was retrieved is a setting in the account database | A column | It is about the list |
| Names in the document browser are shown from the device if all are there, then from the server. If the server fails, those on the device stay | Only from the server | [Document views](2026-12-01-document-views.md) left it for this issue. Waiting for all avoids rows that move |
| The name of a correspondent in the bar of its documents comes from the device, else from the server | Passing it along | A link and a restart have only the ID |

## What cannot be avoided

- Sorted by date, the server may put those without one first (SQLite does when ascending). If they fill
  two screens, the dated ones only arrive with the rest. The list on the device hides this.
- The server sorts names byte by byte, with SQLite at least, so `apple` comes after `Zoe`. On a first load
  a name that belongs above the first row may arrive later. The first row stays where it is, and the
  name is above it.

## Not included

As in the issue. Choosing more than one range, and remembering the filter after a restart.

## Done when

As in the issue.
