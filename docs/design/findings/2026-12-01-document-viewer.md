# Document viewer

Issue [#49](https://github.com/schtibal/paperless-satchel/issues/49). pdfrx 3.2.0 with PDFium
chromium/8125, paperless-ngx 3.5.1 as a disposable test server, made-up documents only.

## The trial

**Not done: a release build on a real Android phone.** None was connected. The issue asks for it before
the rest, to decide whether the package is good enough. Smoothness in particular is open: an emulator
does not show it, and `dumpsys gfxinfo` does not count the frames of Flutter. Only `pdf_view.dart` uses
pdfrx, so another package would replace that file.

| Release APK, all three architectures | Bytes |
|---|---|
| Before | 70,673,637 |
| After | 91,463,218 (+29 %) |
| of that, for arm64: PDFium | 6,598,376 |
| of that, for arm64: compiled Dart | 6,947,800, then 7,865,304 |

A phone needs one architecture only. The permissions of the APK are the same as before.

A made-up scan of 60 pages with 300 dpi and 111 MB, on the phone emulator (API 37, 16 KB pages), release
build:

| What | Result |
|---|---|
| Download until the first page shows, from the same computer | 5.6 s |
| Opening it from the cache, as the package logs it | 2 to 10 ms |
| Memory (PSS), list before | 82 MB |
| Memory, after the download | 331 MB |
| Memory, while scrolling through 44 pages after a download | 342 MB, not growing |
| Memory, opened from the cache after a restart | 189 MB |

## Open reports of pdfrx

- [Closing Windows apps](https://github.com/espresso3389/pdfrx/issues/682): open. Affects
  `AppLifecycleListener.onExitRequested`, which the app does not use.
- [Crash at the start on Android](https://github.com/espresso3389/pdfrx/issues/607): open, without a known
  cause. PDFium starts here when the first document is opened, not with the app. Not seen.
- [Slow scrolling](https://github.com/espresso3389/pdfrx/issues/542): solved by `scrollPhysics`, which is
  set. How it feels is for the real phone.

## pdfrx, read in its source

- It makes requests for `PdfViewer.uri` and with a font manager only. Without one, it takes fonts of the
  device. `pdf_test.dart` draws a PDF with an unknown font while creating an HTTP client fails.
- **The default sizing keeps the zoom when the window changes,** so that info or turning hid a part of the
  page. `PdfViewerSizeDelegateProviderSmart` fits the width again unless the user has zoomed.
- It has no double tap, and shows a menu for text also when selecting text is off. Both are handled here.
- A tap beside the page does not reach it.
- **The label "Page 1" for screen readers is English, and cannot be translated.** To be solved before a
  second language.
- It logs the path of the file it opens, also in release builds. The file has a random name, and its
  folder is named after the account's random ID.
- Its packages have their own licenses, but not those of PDFium and its 20 parts. They are in the archive
  that the build downloads. The release APK has all 22 in its `NOTICES.Z`.
- It brings `url_launcher` as a plugin, which the app does not use.

## Building

- `url_launcher_android` failed on Windows: "Could not close incremental caches" of Kotlin, in two
  of two builds. It works with `kotlin.incremental=false`, now in `gradle.properties`. A known cause are
  packages and project on two drives, as here. The log did not name it, so this is not confirmed.
- `flutter test` compiles a small C library and downloads PDFium too.
- A build of `d:\...` after one of `D:\...` fails on Windows, as before. Delete `build\windows`.
- `flutter test` does not start when a license named in `pubspec.yaml` is missing.

## Dart and Flutter

- **`package:http` does nothing on an abort after the headers as long as nobody listens to the content.**
  The connection would stay open. The client listens and cancels.
- The test binding loads no licenses.
- After `ref.invalidate`, `AsyncValue` still has the old value while it is loading.

## Checked by hand

Phone emulator, release build, behind a proxy that counted requests for the file:

| What | Requests | Result |
|---|---|---|
| Opened | 1 | Shown |
| Restart | 0 | Shown |
| Text document | 1 | "cannot be shown yet" |
| Damaged, then retry | 1 each | Message, then shown |
| Server error, then retry | 1 each | Message, then shown |
| Download of 50 s | 1 | Complete, with progress |
| Closed while downloading | 1 | The server saw it within 2 s. Opened again: downloaded anew |
| Changed on the server, which then fails | 1 | The old one stays, also with 111 MB |
| Changed on the server | 1 | The old one, then the new one |
| `pm trim-caches`, then restart | 1 | Shown |
| Logged out and in again (tablet) | 1 | Downloaded anew |

Turning kept the place. The number is that of the page that fills more of the window, so it may change by
one. Before the sizing was changed, it did once, and the same place came back.

**Not explained:** in one run, the old one did not show when the server failed. The script had closed the
first download of 111 MB after 12 s, probably before it was complete. Four further runs were right, with
the download confirmed first.

Tablet emulator: light and dark, info beside, upright, logout. Windows: `pdf_test.dart`, and a release
build has `pdfium.dll` and `pdfrx_pdfium_gate.dll`.

## Not tested

- A real phone, iOS, a real server, HTTPS from a device, and a slow mobile network.
- Pinching, and Ctrl with the mouse wheel. Both are features of the package.
- The whole app on Windows: login, cache and logout. The data there may belong to someone.
- Real scans, encrypted PDFs other than a made-up one, forms, very large pages.
- Deleting a document that is open at logout on Windows. Files in use are deleted at the next start, which
  #46 tested.
- Builds in CI.
