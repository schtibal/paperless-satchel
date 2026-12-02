# Refresh the document list

Issue: [#75](https://github.com/schtibal/paperless-satchel/issues/75).
Plan: [refresh documents](../plans/2026-12-03-refresh-documents.md).
Findings: [refresh documents](../findings/2026-12-03-refresh-documents.md).
Builds on [offline metadata](2026-12-03-offline-metadata.md), whose notifier can already refresh the first page
in place.

## Why

Documents added, changed or deleted on the server show up only after a restart.

## What it must do

The issue lists it: when the list refreshes, and how. Below are the two decisions it left to the spec, and those
made while writing.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| Closing a document and going back to the browser does not count as opening the page | Refreshing then too | The list is still there, and the user comes back to the same place. Opening it from the menu, and coming back to the app, refresh |
| A quiet refresh within 10 seconds of the last answer to the first page is skipped. Pulling always refreshes | Always refreshing | Starting the app and coming back to it, or choosing the page twice, would ask twice for the same |
| Pages further down are not removed: the first page replaces what it covers, and the saved and earlier documents after it stay, to be fetched again while scrolling | Dropping them | The place stays, and they are fetched again as the issue asks. This is how the notifier of #61 merges pages |
| **When it starts:** the list asks the server when it is built, as before | | |
| **Back from the background:** when the app is resumed. If the lock of #34 is on and locks, after it is unlocked | | The lock comes first, as the issue asks. The check waits until the lock has seen the same event |
| **Opened from the menu:** choosing Documents while the browser is shown refreshes it. Coming from another page builds the list anew, which asks the server already | Refreshing in both cases | The second would ask twice |
| The menu tells which entry was chosen through a provider of the menu, which the browser listens to | The menu calling the browser | The menu does not need to know the browser |
| Only one refresh at a time. One asked for meanwhile waits for the running one | Starting another | The issue |
| Pull to refresh in all three views, with Flutter's `RefreshIndicator`. Its label for screen readers is "Refreshing documents" | A package | It is in Flutter |
| **Without pulling:** a screen reader action "Refresh" on the list, and Ctrl+R or F5 with a keyboard | A button in the bar | There is no room on a phone beside search, view and account. Screen readers offer the action, and keyboards the keys |
| A list that is shorter than the window can be pulled too | | Otherwise a short list could not be refreshed |
| A failed refresh keeps the documents and says so below them, as #61 does. Offline, pulling fails at once with that line | A message that goes away | Same as #61 |

## Not included

As in the issue. Also: pulling the message "no documents", which shows no list. Coming back to the app or
choosing Documents in the menu refreshes it.

## Done when

As in the issue. The phone is left for the user.
