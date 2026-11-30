# Plan: document viewer

Issue: [#49](https://github.com/schtibal/paperless-satchel/issues/49).
Spec: [document viewer](../specs/2026-12-01-document-viewer.md).

One pull request. One new package: pdfrx. For each step: tests with empty stubs, seen failing for the
expected reason, then the code.

1. **Trial.** Size of the release APK before and after. Reports on closing Windows apps, a crash at the
   start on Android, and slow scrolling. A large scan on a real phone comes last (step 9), because none
   was at hand. Steps 2 to 5 do not depend on the package.
2. **Network.** `ApiClient.getFile`: type before content, progress, a time limit for each piece.
   `WrongFileTypeException`.
3. **Cache.** `CachedKind.document`, `FileCache.delete`.
4. **Repository.** `data/cached_files.dart`, shared with thumbnails: cached, then new.
   `data/document_files_repository.dart`. Tests: cached, changed, failed, cancelled, not a PDF, deleted
   file, two accounts.
5. **Provider.** `presentation/document_file_provider.dart`: progress, then the file. Closing cancels.
6. **Widgets.** `pdf_view.dart`, the only file that imports pdfrx, and a rule in
   `test/support/source_rules.dart`. `document_viewer.dart`: loading, shown, and each message. Widget
   tests with a stand-in, in both layouts. Texts in the ARB file.
7. **Licenses.** Those of PDFium and what it contains: `licenses/pdfium.txt`, named in `pubspec.yaml`,
   written by `tools/pdfium_licenses.dart`.
8. **Integration and contract tests.** A synthetic PDF is drawn by the real package on an emulator. The
   app's client downloads the preview of a PDF, and refuses that of a text document.
9. **Checks by hand.** Phone and tablet emulators, Windows, a real phone. Screenshots.
10. **Records and tools.** Findings, README, `docs/tools.md`, `tools/doctor.dart`, `CONTRIBUTING.md`,
    files expected by `builds.yml`.

## Risks

- pdfrx starts PDFium natively. A crash there ends the app. It is started when the first document is
  opened, not when the app starts.
- On Windows, a file in use cannot be deleted. As for thumbnails, it is tried again later.
- Building downloads PDFium and needs a C compiler. CI shows whether its images have both.
