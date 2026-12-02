# Plan: refresh the document list

Issue: [#75](https://github.com/schtibal/paperless-satchel/issues/75).
Spec: [refresh documents](../specs/2026-12-03-refresh-documents.md).

One pull request, on top of the one for #61. No new packages. For each step: tests with empty stubs, seen failing
for the expected reason, then the code.

1. **Notifier.** `refresh({quiet})` returns a future that completes with the running refresh. A quiet one within
   10 seconds of the last answer to the first page is skipped, by `clockProvider`.
2. **Menu.** `menuChoiceProvider` in `features/home/presentation/`: the entry chosen last, with a count, set by
   `HomePage` before it goes there.
3. **Browser.** `RefreshIndicator` around the scroll view of every view, with always scrollable physics. A
   semantics action and Ctrl+R / F5 on the page.
4. **Page.** Refreshes quietly when the app is resumed, after an unlock if the lock is on, and when Documents is
   chosen in the menu while it is shown.
5. **By hand.** Emulator with a disposable server: a document added on the server appears after pulling.
6. **Records.** Findings, README.

## Tests

- Notifier: one at a time, a quiet one skipped soon after, pulling not skipped, a refresh cancelled by logging
  out.
- Widgets: pull in each view; resumed; resumed while locked, then unlocked; chosen in the menu; a failed refresh;
  the semantics action and the keys; layouts.

## Risks

- `RefreshIndicator` needs a scroll view that can be pulled even when it is short.
- The lock and the page hear the same lifecycle event in an order that is not fixed.
