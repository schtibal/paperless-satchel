# Time limit of contract tests that upload

Issue [#73](https://github.com/schtibal/paperless-satchel/issues/73). The contract test of the order of documents
([more documents](2026-12-01-more-documents.md)) ran out of time in CI. Read in the logs of the CI runs of
2026-12-01, and reproduced on disposable test servers, paperless-ngx 3.5.1 with SQLite, on a Windows computer with
Docker in WSL.

## In CI

Of 10 runs of the test, 5 were ended by Flutter's limit of 30 seconds. They are all five runs that failed with the
timeout: `main` after #69 and after #71, #71 (first attempt), and #72 (two attempts of one run).

- The test uploads 4 documents and waits for each. When it passed, it took 21 to 29 seconds. When it was
  ended, it would have taken about 30 to 40.
- Another test that uploads one document and changes it took 5 to 10 seconds.
- So the limit was in the middle of the normal range.

Flutter's limit ends only the test: the code goes on. In four of the five, the log has a second error,
`Expected: [19, 18, 17, 16]`, `Actual: [19]`. The cleanup starts at the limit and deletes the documents that
are there. The fourth was still being processed, so only it was found afterwards. In the fifth run,
three were found. This follows from the code and the times in the logs. The second error was not seen in the runs below.

## With a slow server

The CPU of the server's container was limited (`docker update --cpus`) as soon as it was healthy.

| CPUs | Before | After |
|---|---|---|
| 0.5 | The order test ran out of time, the other 104 passed | All 105 passed |
| 0.2 | All three tests that upload ran out of time, and three others | The tests that upload passed, the three others ran out of time |

The three others do not upload: the files of the import, and lists of correspondents and of tags that are
read over several pages. They have not run out of time in CI, and keep the limit of 30 seconds.

## The change

The three tests that upload, in `app_client_test.dart` and `writes_test.dart`, share `uploadTimeout`: 3 minutes.
One upload waits up to 2 minutes for the server, so for a single document its own error comes before the limit.

With the order in the app changed to `-created,-id` and to `added,id`, the order test still failed, on the order.

## Not tested

- More than one CI run with the change. In the first, the order test took 21 seconds.
- A server that never finishes a document.
