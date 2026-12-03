# Plan: the dashboard

Issue: [#79](https://github.com/schtibal/paperless-satchel/issues/79).
Spec: [dashboard](../specs/2026-12-04-dashboard.md).

One pull request, after the one for #80. No new packages. For each step: tests with empty stubs,
seen failing for the expected reason, then the code.

1. **Settings.** `ViewSettings` already has the dashboard's IDs and order. The user settings also
   give the display name. `SavedView.dashboardView` and `dashboardFields` with their defaults.
2. **Fields of a document.** `DocumentSummary` and its DTO get storage path, owner, shared, ASN,
   pages, number of notes and custom field values. Columns in `documents`, version 8 with its
   migration and saved schema; the recorder saves them.
3. **Names.** Document types, storage paths, users and custom fields: whole lists, kept as JSON in the
   account's settings, cache first. A user without permission has none.
4. **Field texts.** `domain/display_field.dart` (parsing, defaults, what exists) and
   `presentation/field_texts.dart` (each field as text, custom fields by type: text, URL, date, yes
   or no, number, money, select, document links).
5. **Rows.** List, compact and thumbnail items take the fields: a details line, tags on their own
   line in the list. Heights stay fixed. The browser and the page of a view pass them.
6. **Statistics.** `GET /api/statistics/`, kept as JSON, with a provider: cache first.
7. **Page.** `features/dashboard/`: route `dashboard`, menu entry first, start page in the router,
   Back from Documents. Greeting, sections, statistics, hints, offline message, pull to refresh,
   menu choice refreshes.
8. **Contract tests.** The dashboard settings of a user, statistics, and the fields of documents.
9. **By hand.** Throwaway phone and tablet emulators with a disposable server; network off after a
   restart. Screenshots. Windows is built.
10. **Records.** Findings, README.

## Risks

- The start page changes for everyone: router redirects, account switching and the lock.
- The migration must keep the documents there.
- The rows' heights must stay as the browser computes them.
