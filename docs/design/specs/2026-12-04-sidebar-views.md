# Saved views in the main menu

Issue: [#80](https://github.com/schtibal/paperless-satchel/issues/80).
Plan: [sidebar views](../plans/2026-12-04-sidebar-views.md).
Findings: [saved views](../findings/2026-12-04-saved-views.md).
Builds on [navigation](2026-11-30-navigation.md), [narrow menu](2026-12-01-narrow-menu.md) and
[accounts in menu](2026-12-03-accounts-in-menu.md).

## Why

Users of the web app choose saved views for its sidebar. The app's menu has a placeholder for saved
views, with no page behind it.

## Order of the work

The issue depends on the dashboard ([#79](https://github.com/schtibal/paperless-satchel/issues/79))
for the saved views, the user's settings and the page that shows a view. It is built first, so
those parts are built here, and the dashboard uses them. The display fields of a view
(`display_fields`) are part of the dashboard: they need data that the app does not fetch yet, such
as storage paths, owners, notes and custom fields. Until then, a view shows the fields of its
display mode as the document browser does. They were built with the [dashboard](2026-12-04-dashboard.md).

## What it must do

### Menu

- Saved views is no longer a page. It expands and collapses, and lists the sidebar views below it,
  each with its icon and name, and the number of its documents unless the user turned that off
  (`settings.saved_views.sidebar_views_show_count`, on if not set).
- Choosing a view shows it in the main area and marks it as the chosen entry. In a narrow window
  the menu closes first, as for the other entries. Back returns to the page before it.
- Whether the entry is expanded is kept on the device, for all accounts. It starts expanded.
- When there are no sidebar views, the expanded entry says so, with a hint that they are chosen in
  the web app.
- Long names end with an ellipsis. Many views scroll with the rest of the menu.

### Which views, in which order

From `GET /api/ui_settings/`, so each user has their own:

- Shown: the IDs in `settings.saved_views.sidebar_views_visible_ids`. None when it is empty or
  missing.
- Order: `settings.saved_views.sidebar_views_sort_order`. Views that are not in it follow, in the
  order of the server, which is by name.
- IDs of views that do not exist or that the user cannot see are skipped.
- The views come from `GET /api/saved_views/`, all pages. A user without permission to see saved
  views has none.

### The page of a view

- Its name and icon in the top bar. Each of the 57 icons of the web app has a counterpart, and a
  funnel stands for one that is not set or not known.
- Its filter rules, turned into query parameters of `/api/documents/` as the web app does, since
  the server does not apply a saved view itself. All 51 rule types of paperless-ngx 3.5.1.
- A rule type that the app does not know shows a message instead of documents that may be wrong.
- Its sort: `ordering` is the sort field, with `-` when reversed. The ID follows as a tie-breaker,
  except after a custom field, where the server does not allow one.
- Its display mode: table as the list, small cards as compact, large cards as thumbnails, small
  cards if not set (as in the web app). The user cannot change it here.
- More documents while scrolling, pull to refresh, and the keys and refreshes of the browser.
  Touching a document opens it, and Back returns to the view at the same place.

### Loading

- The menu shows the views and counts on the device at once, and asks the server in the
  background when the app starts or comes back, and when the entry is expanded. Not again within
  10 seconds.
- The counts are asked for after the views, one request per view, and hold up nothing. A count
  that fails keeps the one on the device, or none.
- The documents of a view are kept in its order on the device. Offline, the view shows them with
  the message of the browser.
- Each account has its own views, in its own database.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| A hidden menu shows nothing of the views | A pop-up list of them | The user decided so on the issue |
| Views are listed even if Saved views is hidden in the web app (`hidden_items` has `saved_views`) | Hiding them | In the web app that setting hides only the link to the page that manages views, and the sidebar views stay ([findings](../findings/2026-12-04-saved-views.md)) |
| No refresh on a timer | Refresh every few minutes | The web app does not either |
| A view's query is its ID. The list asks the views for its rules | The rules in the query | The viewer finds the document's title in the list by the query, so the route must build the same query without the rules |
| A saved view is kept as the JSON of the server, in a table with its count and documents | A column for each setting | The dashboard needs more of its settings, which can then be read without a migration |
| The user's settings are kept as the JSON of `settings.saved_views` in the account's settings | A table | One small object |
| `page_size` is not used here | Pages of that size | The page scrolls. The dashboard uses it |

## Not included

A page that lists all saved views; creating, changing or reordering views; choosing which views
show in the sidebar; display fields (with #79).

## Done when

The sidebar views of a test server user are listed in the chosen order with their counts, and
each opens with the right documents, sort and mode, on an Android phone and a tablet emulator;
another user of the same server sees their own; and they show again with the network off after a
restart. iOS stays unverified while its CI jobs are paused.
