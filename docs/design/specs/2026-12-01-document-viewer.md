# Document viewer

Issue: [#49](https://github.com/schtibal/paperless-satchel/issues/49).
Plan: [document viewer](../plans/2026-12-01-document-viewer.md).
Findings: [document viewer](../findings/2026-12-01-document-viewer.md).
Changed by [encrypted cached files](2026-12-01-encrypted-files.md): files are encrypted, can be kept at logout,
and pdfrx gets the content instead of a file.

## Why

Reading a document is what the app is for. Until now, opening one shows a placeholder.

## What it must do

- **Show** the PDF from `documents/{id}/preview/` in both layouts: the archived version if there is one,
  otherwise the original. All pages, scrolling from one to the next. Zoom by pinching, double-tapping,
  and Ctrl with the mouse wheel. The page number and the number of pages.
- **Keep** the page when info is opened, the device is turned, or a newer version arrives.
- **Download** with the account's client only. Progress, as a share if the server gives the size. Closing
  the document cancels it. The time limit of 30 seconds starts again with each piece of data.
- **Cache:** kind `document` in the manifest. A cached document is shown without a request for the file,
  also after a restart. When `modified` differs, the cached one is shown until the new one has arrived,
  and stays if that fails. Logging out and removing the account delete it.

## When something is wrong

| Situation | Behavior |
|---|---|
| Not a PDF | A message that this type cannot be shown yet. Not downloaded further, and not stored |
| Damaged PDF | A message, and a retry that downloads it again |
| Protected by a password | A message that it cannot be shown yet |
| No connection, time limit, server error | The cached one, otherwise a message and a retry |
| No permission, or deleted on the server | A message |
| The system has deleted the file | Counts as not cached |

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| pdfrx 3.2 | pdfx, flutter_pdfview, syncfusion, webview_flutter, another app | The comparison is in the issue |
| One widget of our own uses pdfrx. An architecture test forbids it elsewhere | pdfrx in several places | It can be replaced |
| pdfrx gets a file, and never an address or a font manager | Its own download, and fonts from the web | It then makes no requests. The token stays with the client |
| A download is held in memory until it is complete | Writing it to a file as it arrives | An interrupted one leaves nothing by construction |
| The type is checked before the content is received | After | What cannot be shown is not downloaded |
| A time limit for each piece of data, for all files | One for the whole answer | A large document takes longer than 30 seconds on a slow connection |
| A retry after damage deletes the cached file first | Opening the same file again | It would be damaged again |
| A page fits the width, up to 880 wide for A4, and again when the width changes. A zoom that the user chose stays | Keeping the zoom always, as pdfrx does by default | Info beside the document hid a part of the page |
| The viewer keeps the page itself | Leaving it to pdfrx | It must survive a new version of the file, and a new list |
| Licenses of PDFium as a file, which a tool writes | Those in the packages | They lack PDFium's. A test fails when the release changes |
| Text selection and links are off | What pdfrx does by default | Not part of this step |

## Known limits

- Cached documents are **not encrypted** (#48), and the cache has **no size limit** (#47). They can be
  read by whoever has access to the app's private storage. To be decided before the first public release.
- A document must fit in memory while it is downloaded.
- Fonts that a PDF does not contain are replaced by those of the device, and never downloaded.
- Screen readers hear "Page 1" from pdfrx in English, in addition to the app's own label.
- The trial on a real phone, which the issue asks for first, is open. See the findings.
- iOS is unverified while its CI jobs are paused.

## Not included

Other file types, entering passwords, selecting text, links, searching in the document, page thumbnails,
sharing, printing, opening in another app, downloading in advance, and keeping files at logout.

## Done when

Documents from a test server can be read on a real Android phone and on Windows, open again after a
restart without another download, and are replaced when they change on the server.
