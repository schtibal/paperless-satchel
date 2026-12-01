# Contributing

Paperless Satchel is at an early stage and is not yet ready for code
contributions. Ideas are welcome as issues.

When you contribute code, you agree to license it under the GNU General Public
License, version 3, with the additional permission in
[LICENSE-EXCEPTION.md](LICENSE-EXCEPTION.md). Only submit code that you have the
right to license on those terms.

Never include access tokens, server addresses or real documents in issues,
commits, screenshots or test data.

## Setup

Install the Flutter version in
[.github/flutter-version.txt](.github/flutter-version.txt), then run this from
the repository root:

    dart tools/setup.dart

`dart tools/doctor.dart` says what else you need, without changing anything. Building and testing
need a C compiler, and download SQLCipher and PDFium from GitHub the first time.

Setup also enables a pre-push hook that runs `dart tools/check.dart`: format,
localization, analysis and tests.

After changing a database table or a DTO, run `dart run build_runner build`. Generated
`*.g.dart` files are not committed. The databases hold data that exists nowhere else: raise the schema
version, add a migration, and save the new schema in `drift_schemas/`.

If the Flutter on your PATH is another version, put the pinned one first for
that terminal, and tell the hook where it is:

    git config satchel.flutterSdk /path/to/flutter

Update Flutter, Gradle, the Android Gradle plugin and Kotlin together. Use the
versions that `flutter create` gives a new app.

Release targets are Android and iOS. The Windows target is for development only.

## Pull requests

- Link an issue with `Closes #12`, or `Part of #12` if it stays open.
- Include screenshots for UI changes.
- Add design records as [docs/design](docs/design/README.md) says: a spec and a plan
  before the code, and findings in the same pull request.
- Describe new or changed tools in [docs/tools.md](docs/tools.md).
- Run `dart tools/check.dart` first. CI runs it too, and builds for Android.
  The iOS jobs are paused, and run only when started by hand.

## Code

- Write original code. Do not copy or closely paraphrase other clients.
- Write a failing test before the code that makes it pass.
- Layout: `lib/core`, `lib/features/<feature>/{data,domain,presentation}` and
  `lib/shared`. DTOs stay in `data/`.
- Put the routes of a feature in one file, add them in `lib/app_router.dart`, and keep pages of an
  account below its address.
- Requests go through `ApiClient`, which belongs to one account. DTOs are hand-written, and
  tested against the schema saved in `api_schema`. Add what a new DTO needs to
  `tools/src/api_schema.dart`, and run `dart tools/test_server.dart schema`.
- Entities are immutable, with `copyWith`.
- Keep files to 200-400 lines, 800 at most.
- Group imports with a blank line between groups: Dart, Flutter, packages, local.
- Name providers `<noun>Provider` or `<noun>NotifierProvider`.
- Build paths with `p.join` and `Directory.systemTemp`.
- Tests restore process-wide state with `addTearDown`.
- Never bypass TLS verification.

## Tests

- Tests in `test/` cannot use the network. Use a fake.
- Show widgets with `tester.pumpApp` from `test/support`. It sets the locale and
  text direction. `testLayouts` checks a page in every layout: give each new page one.
- `test/architecture` checks the layers, DTO locations and hard-coded text. When
  you add a rule, add a test that proves it catches a violation.

| To run | You need |
| --- | --- |
| `dart tools/check.dart` | Flutter, a C compiler, and on Windows Developer Mode |
| `dart tools/test_server.dart test` | Docker with Compose 2.17 or later |
| `dart tools/dev_server.dart start` | The same |
| `integration_test/storage_test.dart` and `login_test.dart`, which delete all accounts | An emulator without data you need |
| `integration_test/pdf_test.dart` | An emulator, or Windows |
| The app on Android | Android SDK, and an emulator or phone |
| The app on iOS | A Mac with Xcode |
| The app on Windows | Visual Studio with C++ ATL |

### Contract tests

Tests in `contract_test/` use a real paperless-ngx server. They are not part of
the pre-push hook. CI runs them on Linux.

    dart tools/test_server.dart test

This starts a server on a free port, fills it from `tools/paperless/export`, runs
the tests and deletes it. Options for `flutter test` can follow. It takes about a
minute, 600 MB of memory, and 4 GB of disk space for the images, which stay
downloaded. The server accepts connections from your computer only.

Docker can run on your computer or, on Windows, in your default WSL distribution.

- Read with `readerApi`, which sees only the export. Write with `adminApi`, and
  only to what your test creates, so that tests can share a server.
- Give a test that uploads documents `timeout: uploadTimeout`. Flutter ends other tests after
  30 seconds, which can be too short in CI.
- To change the data, edit `tools/src/seed_data.dart`, run
  `dart tools/test_server.dart seed`, and commit the result. All data must be made
  up.
- To use a server while a command runs, such as the app:
  `dart tools/test_server.dart run <command>`. An Android emulator reaches it at
  `10.0.2.2` and the port shown. A phone can use `adb reverse tcp:8000 tcp:<port>`.

They refuse to run against any server that was not started for them.

### Dev server

A paperless-ngx server for interactive work, which keeps its data:

    dart tools/dev_server.dart start

The first time, it is filled with demo data. `stop` keeps the data, and `reset` **deletes**
it and brings back the demo data. Tests do not use it. It is at `http://127.0.0.1:8010`. An
Android emulator reaches it at `http://10.0.2.2:8010`. A phone can use
`adb reverse tcp:8010 tcp:8010`, and then the first address.

### A server for development builds

A development build can start with the address and username of a server filled in. It asks for the
password once, and then stays logged in, also after a rebuild.

**The dev server.** Start it with `dart tools/dev_server.dart start`. Then start the app with the
address for where the app runs. The password is filled in too.

On an Android emulator:

    flutter run --dart-define=SATCHEL_DEV_SERVER=http://10.0.2.2:8010 --dart-define=SATCHEL_DEV_USERNAME=admin

On Windows, or on a phone after `adb reverse tcp:8010 tcp:8010`:

    flutter run --dart-define=SATCHEL_DEV_SERVER=http://127.0.0.1:8010 --dart-define=SATCHEL_DEV_USERNAME=admin

**Your own paperless-ngx server.**

1. On your server, add a user for development, with permissions to view only. Do not use your own user.
2. Copy `dev/example.json` to `dev/local.json`. Git ignores the copy.
3. In `dev/local.json`, put the address of your server and the name of that user.
4. Run `flutter run --dart-define-from-file=dev/local.json`.
5. Type the password in the app. Never put it in a file.

Test everything that writes on the dev server instead. When you no longer need the user, delete it or
its token on your server. Keep the address, tokens and documents of your server out of logs,
screenshots and issues.

**In VS Code,** copy `dev/launch.example.json` to `.vscode/launch.json`. Each of these three ways is then
in the list of "Run and Debug". Git ignores the copy.

On Android, development builds are an app of their own, called Satchel Dev. Its data is apart from that
of other installs.

## Test builds

CI builds an app for Android and Windows from `main` and from pull requests of this repository. On
GitHub, sign in, and use the links in the comment on the pull request. For `main`, open Actions, then
Builds, then a run, and download from Artifacts. They are kept for 7 days. Their names hold the commit.
They keep their data apart from other installs.

- **Android:** open the `.apk` on the phone, and allow the browser or file app to install it. It is
  called Satchel Test. A later build updates it and keeps the accounts. Uninstalling deletes them.
- **Windows, 64-bit:** extract the zip to a new folder, and start `paperless_satchel.exe`. It is not
  signed, so Windows may warn. Windows is for development only, not a release target. Data stays in
  `%APPDATA%\Paperless Satchel contributors\Paperless Satchel Test`, and cached files in the same
  folder of `%LOCALAPPDATA%`.

The signing key and the settings are described in [docs/tools.md](docs/tools.md#test-builds).

## Text and localization

- Put all user-facing text in `lib/l10n/app_en.arb`, with a description for
  translators. Use ICU plurals, and do not join strings to build sentences.
- After changing it, run `flutter gen-l10n` and `dart tools/pseudo_locale.dart`,
  and commit the results.
- To see longer, accented text, run the app with
  `--dart-define=SATCHEL_PSEUDO=true`.
- Use directional padding and alignment so right-to-left layouts work.

Design records are in [docs/design](docs/design/README.md), and all tools are described
in [docs/tools.md](docs/tools.md).
