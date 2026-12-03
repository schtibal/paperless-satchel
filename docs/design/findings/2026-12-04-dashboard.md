# The dashboard

Issue [#79](https://github.com/schtibal/paperless-satchel/issues/79).
Spec: [dashboard](../specs/2026-12-04-dashboard.md). See also [saved views](2026-12-04-saved-views.md).

Read in the source of paperless-ngx 3.5.1, and checked by contract tests against the test server
where it says so.

## The web app's dashboard

- A view without a display mode is a table on the dashboard, but small cards in the document list.
  Without fields, the dashboard shows created, title, tags and correspondent; the list all but
  added. A view shows `page_size` documents, 10 if not set.
- Fields are left out when the user may not see them: tags, correspondents, document types,
  storage paths, notes and custom fields need their view permission, the owner needs permission to
  see users. `/api/ui_settings/` lists the user's permissions, such as `view_tag`. Checked by a
  contract test: the reader has `view_document` but not `view_user`, and gets no users from
  `/api/users/`.
- The greeting uses the first name, else the username. The web app uses `??`, so an empty first
  name gives no name at all; the app takes the username then.
- Statistics come from `/api/statistics/`: total documents, documents with an inbox tag (null
  without one), characters, the highest ASN (0 when there is none), and the count of each MIME
  type. A user without global statistics permission gets those of the documents they may see.
  Checked by a contract test: the reader's total is the number of their documents, the inbox count
  that of their documents with the inbox tag, the file types add up to the total, and the ASN is
  the highest of the export.

## Fields of documents

- `/api/documents/` gives `storage_path`, `owner`, `is_shared_by_requester`,
  `archive_serial_number`, `page_count`, `notes` (each note, not a number) and `custom_fields`
  (`field` and `value`). The app asks for them with every list, and keeps them; the account database
  is now version 8.
- Custom field values: money as text with an optional currency code in front, such as `EUR84.20`,
  else the field's `default_currency`; dates as `2026-02-01`; yes or no as booleans; select fields as
  the ID of an option (`extra_data.select_options`); document links as lists of IDs. 3.5.1 has ten
  types (`DataTypeEnum` in the saved schema). Checked by a contract test: the seeded bill shows
  "Amount: €84.20", "Due: Feb 1, 2026" and "Paid: Yes".

## In the app

- The heading of a section first shared its width equally with "Show all", so short names wrapped
  and the button sat in the middle. Seen on the phone emulator; now the button takes at most a
  third, with a widget test.
- The bar of file types had no height: a colored box without a child takes none in a row. Seen on
  the phone emulator; now the row stretches its parts, with a widget test.
- The ASN was grouped like an amount ("1,002"). It names a document, so it is shown plainly, as in
  the web app.
- Statistics that cannot be touched merged into the node of their section for screen readers. Each
  is its own node now.
- Offline, a section of a view that is not in the sidebar has no count: counts are kept only for
  sidebar views, and the list has no total without the server.

## Checked by hand

Two throwaway Android emulators (API 37, a phone 1080 x 2424 and a tablet 2560 x 1600) against a
disposable test server, where the admin (first name set) had three dashboard views in a chosen
order, one in each mode, with fields including custom fields and notes:

- Phone: the app starts on the dashboard with the greeting, the views in order with their modes,
  page sizes and fields; touching and holding a document lists its correspondent and tags; "Show
  all" opens the view and Back returns; the statistics with the bar of file types; Back on the
  dashboard leaves the app.
- Phone, network off after a restart: the dashboard of the device with the offline message.
- Tablet: the reader sees their own, with no views chosen and their statistics; the admin, added as
  a second account, sees theirs beside the panel, with Dashboard first and marked.
- Windows: the app builds. It was not run.

## Not tested

- A real phone, iOS, a screen reader, and a server with many views or custom fields.
- Select and document link fields, and owners, against a server. They are covered by unit tests.
- Twice the text size, right to left and the pseudo-locale on a device; widget tests only.
