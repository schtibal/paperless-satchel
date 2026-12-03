# Plan: saved views in the main menu

Issue: [#80](https://github.com/schtibal/paperless-satchel/issues/80).
Spec: [sidebar views](../specs/2026-12-04-sidebar-views.md).

One pull request. No new packages. For each step: tests with empty stubs, seen failing for the
expected reason, then the code.

1. **Domain.** `features/saved_views/domain/`: `saved_view.dart` (the view and its filter rules),
   `filter_rules.dart` (rules to query parameters and ordering, unknown rule types),
   `view_settings.dart` (visible IDs, order, counts) and `arrange_views.dart`.
2. **Data.** `SavedViewDto` and the saved schemas `SavedView`, `PaginatedSavedViewList`,
   `SavedViewFilterRule` (`dart tools/test_server.dart schema`). Table `saved_views` (JSON, count,
   documents), version 7 with its migration and saved schema. `SavedViewsRepository`: cached views
   and settings, all pages of `saved_views/`, `ui_settings/`, counts.
3. **Documents of a view.** `DocumentsQuery.viewId`. `DocumentsRepository.page` takes parameters
   and ordering; `saved` reads the view's documents in their order. `mergeAt` puts a page in place
   by position, for orders the app cannot compare. The notifier asks the views for the rules, and
   keeps each page's documents for the view.
4. **Provider.** `SavedViewsNotifier` per account: cache first, then the server, then the counts.
   Quiet refreshes are skipped within 10 seconds. The expanded entry is a setting in the app
   database.
5. **Menu.** `SidePanel` gets the account and the chosen view. `SavedViewsEntry` expands, lists,
   counts and says when there are none. The shell keeps the views alive and refreshes them when
   the app comes back (after the lock, shared with the browser's refresher).
6. **Page.** `views/:view` and the viewer below it. `ViewPage` with the view's name, icon and mode,
   the message for unknown rules and for a view that is gone. The notice below the list is shared
   with the browser. `MenuChoice` knows the view, so that choosing it again refreshes it.
7. **Contract tests.** A view with sidebar visibility and order in the admin's settings; the
   reader's settings differ. The documents of a view with tag, correspondent, date and boolean
   rules match those of the plain filters.
8. **By hand.** Throwaway phone and tablet emulators with a disposable server; network off after a
   restart. Screenshots. Windows is built.
9. **Records.** Findings, README, tools.md if a tool changes.

## Risks

- A view whose definition changes while its page is open: the list starts again.
- Merging by position can repeat or skip documents when the server changes between pages, as the
  browser can.
- The migration must keep the data there.
