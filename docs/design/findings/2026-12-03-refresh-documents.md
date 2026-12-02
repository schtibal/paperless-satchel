# Findings: refresh the document list

Issue: [#75](https://github.com/schtibal/paperless-satchel/issues/75).
Spec: [refresh documents](../specs/2026-12-03-refresh-documents.md).
Plan: [refresh documents](../plans/2026-12-03-refresh-documents.md).

## On the emulator

A throwaway Android emulator (API 37, Pixel 9 profile) with a profile build and the disposable server
(paperless-ngx 3.5.1). Logged in as `admin`, then a made-up note was uploaded with the admin token while the app
showed the documents. About 30 seconds later, a single pull of the list showed "Added on the server" at the top.

Not checked on the emulator: coming back from the background, the lock, the menu, the keys and the screen reader
action. Widget tests cover them.

## Surprises

- A screen reader action on a `Semantics` around the scroll view is not on the node of the scroll view. The
  test looks for the node that owns the action.
- The semantics owner is that of the view, not `rootPipelineOwner`, which has none in tests.
- On a phone, the second page is requested as soon as the list is shown, because its end is within three
  windows. Tests count only requests for the first page.
- Keys reach `CallbackShortcuts` only from a focused widget below them. The page has a `Focus` with `autofocus`,
  which takes the focus only when nothing else has it.

## Tests seen failing first

The notifier (3 of 5; the other two guard behaviour), the menu choice (2), the page (17 of 18; "coming back
soon after the last answer asks for nothing" guards behaviour).

## Not tested

- A real Android phone: left for the user, as the issue asks.
- iOS, while its CI jobs are paused. Windows was not run, so Ctrl+R and F5 were only seen in widget tests.
- The order of the lock and the page on a real resume: the page waits one microtask for the lock.
