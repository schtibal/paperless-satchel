# Thumbnails

Issue [#46](https://github.com/schtibal/paperless-satchel/issues/46). Measured with `curl` on a
disposable test server, paperless-ngx 3.5.1, with the made-up documents of the export.

## Server

- `GET api/documents/{id}/thumb/` accepts `Accept: application/json; version=10`, and answers with
  `image/webp`, `content-length`, `etag`, `last-modified` and `cache-control: no-cache`.
- Without a token it answers 401, and for an unknown document 404.
- The 13 thumbnails have 2.0 to 3.5 KB. They are of simple pages, so those of scans will be larger.
- `modified` has microseconds and ends with `Z`. Changing a title changes it.
- **Reprocessing a document does not change `modified`.** The task `reprocess_document` succeeded and
  wrote the thumbnail again (`last-modified` changed). Its content, and so its `etag`, stayed the same
  here. That a different thumbnail would go unnoticed follows from this, and was not seen.

## Cache folder

`getApplicationCacheDirectory()` gives `cacheDir` on Android, `NSCachesDirectory` on iOS and
`LocalAppData` on Windows, with company and product below it. The application support folder is in
`RoamingAppData` on Windows (read in the source of `path_provider`).

## Dart and Flutter

- When a subscription to an `async*` stream is cancelled while its function waits, an error thrown
  there afterwards is unhandled. Riverpod cancels when nobody looks any more. The stream therefore
  ends without an error after a cancel. Seen in a test.
- Without an `errorBuilder`, a picture that cannot be read shows its error in debug builds, and no
  exception reaches the test. The test looks for the widget that shows it.
- In a widget test, a picture from a file needs real time and several pumps.
- Closing a `StreamController` that nobody listened to never completes. In a tear-down, the test hangs.

## Checked by hand

With a disposable test server behind a proxy that counted the requests, and 13 made-up documents.
Android emulators with API 37, a phone and a tablet:

| What | Requests for thumbnails | Files |
|---|---|---|
| Phone: restart, and an update of the app | 0 | 10 |
| Title changed on the server, then restart | 1 | 10 |
| `pm trim-caches`, which emptied the folder, then restart | 10 | 10 |
| The same while the app runs, then scrolling away and back | 6 | 6 |
| Tablet: logging out | not counted | 13, then 0 |

- `pm clear --cache-only` did nothing on this image.
- Light theme in both layouts. Dark theme on the tablet.
- `login_test.dart` and `storage_test.dart` pass on the phone emulator.

Windows, as a test build, driven by a script: the files are in
`%LOCALAPPDATA%\Paperless Satchel contributors\Paperless Satchel Test\files`. A restart made no
request for thumbnails. Logging out while pictures were shown deleted all 13 files.

**Not explained:** in the first of these runs on Windows, 9 pictures were painted six seconds after the login
although all 13 files were there, and 12 after the restart. Ten more runs painted 12 each time.

## Not tested

- A real phone, iOS, a real server, and HTTPS from a device.
- The button that clears the cache in the settings of Android. `pm trim-caches` was used instead.
- Large thumbnails, a slow connection, hundreds of documents, and how smoothly they scroll.
- A migration on a device. It is tested with the saved schema of version 1 and the real library.
- Deleting files that are in use: on Windows only, in a test. The same test runs on Linux in CI with a
  folder that cannot be written to.
