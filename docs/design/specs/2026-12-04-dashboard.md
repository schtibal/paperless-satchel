# The dashboard

Issue: [#79](https://github.com/schtibal/paperless-satchel/issues/79).
Plan: [dashboard](../plans/2026-12-04-dashboard.md).
Findings: [dashboard](../findings/2026-12-04-dashboard.md), and [saved views](../findings/2026-12-04-saved-views.md).
Builds on [sidebar views](2026-12-04-sidebar-views.md), which built the saved views, the user's
settings and the page of a view.

## Why

The web app opens on a dashboard with the saved views that the user chose for it, and statistics.
The app opened on the list of all documents.

## What it must do

### Page

- Dashboard is the first entry of the menu, above Documents, and the page that the app starts on,
  also after switching accounts. Back on it leaves the app; Back from Documents leads to it.
- A greeting with the user's first name, or their username if there is none, or without a name.
- One section per dashboard view, one under another, in the user's order (as the sidebar views:
  `settings.saved_views.dashboard_views_visible_ids` and `..._sort_order`). Each has the view's
  icon, name and number of documents, its first `page_size` documents (10 if not set), and "Show
  all", which opens the page of the view.
- Statistics: documents in the inbox, if the server has an inbox tag; total documents; total
  characters; the current ASN, if there is one; file types with their share, if there is more than
  one. Hidden when the user may not see them.
- Without saved views, a hint that they are made in the web app. With views but none on the
  dashboard, a hint that they are chosen there.

### Each view

- Display mode as on the view's page, but a table (the list) when not set, as on the web app's
  dashboard.
- Display fields (also on the page of a view): title, created, added, tags, correspondent, document
  type, storage path, notes, owner, shared, ASN, pages and custom fields, in the order given.
  Created, title, tags and correspondent when not set on the dashboard, as in the web app; the
  fields of the browser on the page of a view. Fields that do not exist, and custom fields that the
  user may not see, are left out.
- Touching a document opens it. Back returns to the dashboard at the same place.
- Touching and holding a document lists its correspondent and tags; choosing one shows the
  documents with it. Screen readers have the same as an action of the document.
- Pages opened from the dashboard ("Show all", the inbox, related documents) are placed over it,
  so that Back returns to it.
- If one view fails, the others are shown, and it has its own message and retry. A view with a rule
  that the app does not know says so.

### Loading

- What the device has is shown at once: views, counts, documents of each view, statistics, and the
  names that fields need.
- Refreshed when the app starts or comes back (as the views), when Dashboard is chosen in the menu,
  and by pulling down.
- Offline, the dashboard of the device is shown with a message.
- Each account has its own.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The dashboard is a page of its own, beside the account's pages; Documents keeps its address | Moving the browser below the dashboard | Every address of the browser, its filters and documents would change |
| A section shows the first documents of the view's list, which its page uses too | A request of its own with `page_size` | "Show all" and the viewer find the documents at once, and offline they are the same |
| Fields go on one line below the title, with tags on their own line | A table with columns | The browser places rows by fixed heights, and a phone has room for two columns at most |
| The title is always the heading of a row, also when the view does not list it | Leaving it out | A row without it cannot be told apart from another |
| Names of document types, storage paths, users and custom fields are kept as the server's JSON | Tables | Small lists that are read whole |
| Shown anyway if the user hid the dashboard in the web app | Hiding it | The app opens on it (user's decision on the issue) |
| Correspondent and tags of a document are reached by touching and holding it | Touching them in the row | Inside a row they are too small to be touched reliably, and the layout tests require 48 points for each target |
| Fields that the user may not see are left out, by the permissions in the user settings | Showing them empty | As the web app does |
| Not changeable in the app; no paging through a view's documents in the viewer | | Later (user's decisions on the issue) |

## Not included

The welcome tour and the upload section of the web app; creating or changing views; reordering by
dragging; documents of a view that were never retrieved, offline. Touching a document type, storage
path, owner or file type to filter by it: the browser has no such filters yet.

## Done when

The dashboard of a test server user shows each of their dashboard views in the chosen order, with
the right documents, sort, mode, fields and icon, and the statistics, on an Android phone and a
tablet emulator; another user of the same server sees their own; and it shows again with the network
off after a restart. iOS stays unverified while its CI jobs are paused.
