# Saved views

Issue [#80](https://github.com/schtibal/paperless-satchel/issues/80), for
[#79](https://github.com/schtibal/paperless-satchel/issues/79) too.
Spec: [sidebar views](../specs/2026-12-04-sidebar-views.md).

Read in the source of paperless-ngx 3.5.1 (the web app in `src-ui/src/app` and the server in
`src/documents`), checked by contract tests against the test server where it says so.

## Which views the user chose

- A saved view no longer has `show_on_dashboard` and `show_in_sidebar`. The user's settings have
  them, in `settings.saved_views` of `GET /api/ui_settings/`: `dashboard_views_visible_ids`,
  `dashboard_views_sort_order`, `sidebar_views_visible_ids`, `sidebar_views_sort_order` and
  `sidebar_views_show_count`. The web app's keys are `general-settings:saved-views:...`, with `:` as
  a level and `-` as `_`. Checked by a contract test: views of version 10 have neither field, and
  the settings that the admin saved come back.
- For older API versions, the server still accepts the two fields and writes them into the user's
  settings. Not tested.
- The web app shows the views whose IDs are in the list. The sort order comes first, then the others
  in the order of the list of views, which the server sorts by name (`SavedView` is ordered by
  name). IDs of views that do not exist are skipped.
- Each user has their own settings. Views follow the usual permissions: a user sees their own, those
  shared with them, and those without an owner. Checked by a contract test: the reader sees only
  the view of the export, and none of the admin's.
- Hiding "Saved views" in the web app's sidebar (`settings.sidebar.hidden_items` has
  `saved_views`) hides only the link to the page that manages views. The views chosen for the
  sidebar are still listed (`app-frame.component.html`).
- The web app counts the documents of each sidebar view with one request each (`page_size=1`,
  `fields=id`), only when counts are on, and again when a document was added.

## How a view becomes a request

- The server does not apply a saved view. The web app turns each rule into a query parameter of
  `/api/documents/` (`queryParamsFromFilterRules` in `utils/query-params.ts`, with the table in
  `data/filter-rule-type.ts`). 3.5.1 has 51 rule types, numbered 0 to 50; the saved API schema
  lists the same in `RuleTypeEnum`.
- Values of the same type with several values are joined with commas. Yes or no is sent as 1 or 0.
  For correspondent, document type and storage path, a null value means "has none"
  (`..._isnull=1`) and `-1` means "has any" (`..._isnull=0`).
- The old text searches (0 and 19) are sent with the parameters of the index search
  (`title_search`, `text`), as are their successors (48 and 49).
- The legacy custom field rules (38 and 39) are sent as they are. The web app changes them into a
  custom field query only for addresses of its own pages.
- `ordering` is the sort field with `-` when reversed. The server reads everything after
  `custom_field_` as a number, so nothing may follow a custom field. With an index search (`text`,
  `title_search`, `query`, `more_like_id`), it reads `ordering` as one field. The app adds the ID as
  a tie-breaker in all other cases, so that pages do not repeat or skip documents with the same
  value.
- Combining `text` with `title_search` is refused by the server; only each with `query` is
  allowed. Not tested.
- Checked by contract tests: views with a tag, without a correspondent, created on or after a
  date, and without tags have the same documents as the reader's documents filtered on the device;
  the tag view in its order (created, newest first, then ID); and the count of a view is that of
  its documents.

## Display

- Display modes are `table`, `smallCards` and `largeCards`. The web app's document list uses small
  cards when a view has none. The dashboard has its own defaults (10 documents; created, title, tags
  and correspondent).
- The server has 57 icons for views (`IconEnum`). A view made without one gets `funnel` from the
  server, seen in a contract test. The web app shows a funnel when a view has none.

## In the app

- Views are kept as the server's JSON, so that a newer server's fields do not need a migration.
  The account database is now version 7, with the table `saved_views`.
- The documents of a view are kept as a list of IDs in its order, as far as they were retrieved.
  Pages are merged by position, because the app cannot compare a view's order.
- With twice the text size, the count beside a view's name overflowed the line of the menu. It now
  gives way. Seen in a widget test of the layouts.

- With a count beside the name, the name and the count first shared the free space equally, and
  short names were cut. Seen on the phone emulator. The count now takes what it needs, at most a
  third of the line.
- The note "no saved views are chosen" merged into the node around the entry, and was read before
  it. Seen in the semantics tree on the tablet emulator, and now in a widget test.

## Checked by hand

Two throwaway Android emulators (API 37, a phone 1080 x 2424 and a tablet 2560 x 1600) against a
disposable test server, where the admin had four sidebar views (two in a chosen order) and a view
not in the sidebar:

- Phone: the menu lists the views in the chosen order with icons and counts. A view shows its
  documents with its sort and mode (large cards, and the list with correspondent and tags). A
  document opens, Back returns to the view, and Back again to the documents.
- Phone, network off after a restart: the menu shows the views and counts of the device, and a view
  its saved documents with the browser's message.
- Tablet: the reader, who chose no views, sees the hint; after adding the admin as a second account
  and switching to it, the admin's views are listed, and the chosen one is marked in the panel.
- Windows: the app builds. It was not run.

## Not tested

- Rule types other than tag, correspondent, created and tagged against a server: custom field
  queries, owners, sharing, index searches and "more like".
- A real phone, iOS, a screen reader, and a real server with many views.
- Twice the text size, right to left and the pseudo-locale on a device; they are covered by widget
  tests only.
