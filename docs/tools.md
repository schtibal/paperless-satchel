# Developer tools

Run everything from the repository root, with the Flutter version in
[.github/flutter-version.txt](../.github/flutter-version.txt) first on your `PATH`.
`test/tools/tool_docs_test.dart` fails when a tool or a `SATCHEL_` setting is missing
here.

| I want to | Run |
|---|---|
| Prepare a fresh clone | `dart tools/setup.dart` |
| See what my computer lacks | `dart tools/doctor.dart` |
| Check my work before pushing | `dart tools/check.dart` |
| Update the pseudo-locale | `dart tools/pseudo_locale.dart` |
| Run the contract tests | `dart tools/test_server.dart test` |
| Use a disposable server | `dart tools/test_server.dart run <command>` |
| Start a server that keeps its data | `dart tools/dev_server.dart start` |
| Bring back its demo data | `dart tools/dev_server.dart reset` |
| Rebuild the test data | `dart tools/test_server.dart seed` |
| Update the saved API schema | `dart tools/test_server.dart schema` |

## Setup and checks

### `tools/setup.dart`

Prepares a clone. Safe to run again.

- **Needs:** the pinned Flutter, git, and network access for packages.
- **Does:** checks the Flutter version, runs `flutter pub get --enforce-lockfile` and
  `flutter gen-l10n`, generates code with `build_runner`, and sets `core.hooksPath` to `hooks` in this clone's git
  configuration. Stops with exit code 1 at the first failure.
- **Tests:** `test/tools/setup_test.dart`.
- **Design:** [project foundation](design/specs/2026-11-29-project-foundation.md).

### `tools/doctor.dart`

Lists what each level of work needs and how to fix what is missing. Changes nothing.

- **Checks:** Flutter version, packages, generated code, pre-push hook, a C compiler, Docker
  with Compose 2.17 or later, the Android SDK, on a Mac Xcode, and on Windows Developer Mode
  and the C++ ATL component of Visual Studio.
- **Exit code:** 0 when nothing is missing, otherwise 1. You may not need every level.
- **Side effect:** looking for Docker inside WSL starts WSL.
- **Tests:** `test/tools/doctor_test.dart`.
- **Design:** [test server](design/specs/2026-11-29-test-server.md).

### `tools/check.dart`

The checks shared by the pre-push hook and CI: format, localization, analysis, tests.
Runs all of them even after a failure, then names those that failed.

- **Needs:** packages, generated code, and a C compiler. Does not make them. The first test
  run downloads SQLCipher and PDFium from GitHub. The `sqlite3` and `pdfium_dart` packages
  check them against a hash. `pdfium_dart` also compiles a small library.
- **Changes:** regenerates `lib/l10n/generated`, and fails if that differs from what is
  committed. It does not change the format of files.
- **Exit code:** 0 or 1.
- **Does not run:** contract tests, integration tests, or builds.
- **Tests:** `test/tools/check_test.dart`.
- **Design:** [quality gates](design/specs/2026-11-29-quality-gates.md).

### `hooks/pre-push`

Runs `tools/check.dart` before each push. Enabled by `tools/setup.dart`. Deleting a
remote branch skips the checks.

- **Setting:** `git config satchel.flutterSdk <path>` names a Flutter to use when the
  one on your `PATH` is another version.
- **Design:** [quality gates](design/specs/2026-11-29-quality-gates.md).

### `tools/issue_link.dart`

For CI. Prints the first issue that a pull request links, such as `Closes #12` or
`Part of #12`, ignoring HTML comments.

- **Reads:** the environment variable `PR_BODY`.
- **Exit code:** 1 when no issue is linked.
- **Tests:** `test/tools/issue_link_test.dart`.
- **Design:** [quality gates](design/specs/2026-11-29-quality-gates.md).

### `tools/smoke_test.dart`

For CI, on a Mac: `dart tools/smoke_test.dart <simulator-id>`. Runs
`integration_test/smoke_test.dart` with a limit of 8 minutes. After a timeout, it
**erases** and restarts that simulator and tries once more. A failing test is not
retried.

- **Needs:** Xcode, a started simulator, and packages.
- **Exit code:** that of the test, or 1 after two timeouts.
- **Tests:** `test/tools/smoke_test_test.dart`.
- **Why:** [iOS smoke test](design/findings/2026-11-29-ios-smoke-test.md).

### `tools/pdfium_licenses.dart`

`dart tools/pdfium_licenses.dart <folder>`. Writes the licenses of PDFium, and of what it
contains, to `licenses/pdfium.txt`. Flutter adds that file to the licenses in the app.

- **When:** an update of pdfrx brings another release of PDFium.
  `test/platform/licenses_test.dart` fails then.
- **Needs:** packages, and the folder of an extracted release.
- **Changes:** that file only.
- **Exit code:** 0, 1 when the folder is not an extracted release, 64 for wrong usage.
- **Tests:** `test/tools/pdfium_licenses_test.dart`, `test/platform/licenses_test.dart`.
- **Design:** [document viewer](design/specs/2026-12-01-document-viewer.md).

These steps are for PowerShell on Windows, in the root of the repository. 8125 is an example.

1. Run `flutter test test/platform/licenses_test.dart`. The message contains a line like
   `const pdfiumRelease = 'chromium%2F8125';`. The number at its end is the release.
2. Put that number in the first line, and run all four lines in the same window:

       $release = "8125"
       New-Item -ItemType Directory "$env:TEMP\pdfium-$release"
       Invoke-WebRequest "https://github.com/bblanchon/pdfium-binaries/releases/download/chromium%2F$release/pdfium-android-arm64.tgz" -OutFile "$env:TEMP\pdfium-$release.tgz"
       tar -xzf "$env:TEMP\pdfium-$release.tgz" -C "$env:TEMP\pdfium-$release"

3. Run `dart tools/pdfium_licenses.dart "$env:TEMP\pdfium-$release"`. It prints nothing.
4. In `test/platform/licenses_test.dart`, change `_release` to the new one.
5. Run the test of step 1 again. It passes.

## Development builds

### Settings for a server

They fill in the login form of a debug or profile build. Release builds ignore them and do not contain
them. `CONTRIBUTING.md` has the steps.

| Setting | Holds |
|---|---|
| `SATCHEL_DEV_SERVER` | The address that the login form starts with |
| `SATCHEL_DEV_USERNAME` | The username that it starts with |

- **How to pass them:** `--dart-define=<name>=<value>`, or `--dart-define-from-file=dev/local.json`.
- **`dev/example.json`:** what to copy to `dev/local.json`. Git ignores everything in `dev` but the
  examples.
- **`dev/launch.example.json`:** launch profiles for VS Code, to copy to `.vscode/launch.json`, which git
  ignores too. One each for the dev server from an emulator, the dev server from Windows or a phone, and
  your own server.
- **Passwords and tokens:** there is no setting for them, because settings are compiled into the app.
  Only the public password of the dev server is filled in, for its users at its addresses.
- **Careful:** the output of `flutter run --verbose` can contain the settings. Do not post it.
- **Android:** debug and profile builds are the app Satchel Dev, with the ID
  `io.github.schtibal.satchel.dev` and data of its own. The integration tests delete the accounts of that
  app.
- **Windows:** a debug build and a release build of your own share their data.
- **Tests:** `test/tools/dev_files_test.dart`,
  `test/features/login/presentation/login_prefill_test.dart`.
- **Design:** [spec](design/specs/2026-11-30-dev-settings.md),
  [findings](design/findings/2026-11-30-dev-settings.md).

### `tools/release_check.dart`

For CI: `dart tools/release_check.dart <file>...`. Fails when a compiled release build contains settings
for development, or the password of the dev server. Changes nothing.

- **Needs:** a release build made with `SATCHEL_DEV_SERVER=https://left-out.example.com` and
  `SATCHEL_DEV_USERNAME=left-out-user`. Otherwise there is nothing to find. The files are `libapp.so`,
  taken out of an APK, or `data/app.so` on Windows.
- **Exit code:** 0, 1 when something was found or the file is not the compiled app, 64 without files.
- **Tests:** `test/tools/release_check_test.dart`.
- **Design:** [spec](design/specs/2026-11-30-dev-settings.md).

## Localization

### `tools/pseudo_locale.dart`

Generates `lib/l10n/generated/pseudo_localizations.dart` from `lib/l10n/app_en.arb`:
longer, accented text in square brackets, which exposes missed strings and overflow.

- **When:** after `flutter gen-l10n`. Commit both results. `tools/check.dart` fails when
  they are out of date.
- **Changes:** that file only. Its temporary folder is deleted.
- **Tests:** `test/tools/pseudo_locale_test.dart`.
- **Design:** [test harness](design/specs/2026-11-29-test-harness.md).

To see the result, run the app with `--dart-define=SATCHEL_PSEUDO=true`. Release builds
ignore it and do not contain the text.

## Test server

Design: [test server](design/specs/2026-11-29-test-server.md). What we learned:
[paperless-ngx](design/findings/2026-11-29-paperless-ngx.md) and
[Docker in WSL](design/findings/2026-11-29-docker-in-wsl.md).

### `tools/test_server.dart`

Runs work against a disposable paperless-ngx server, filled from
`tools/paperless/export`.

| Command | Does |
|---|---|
| `test [options]` | Runs `contract_test/`, then the login limit tests on the same server with its default limit. Options go to `flutter test` |
| `run <command> [arguments]` | Runs a command while the server is up |
| `seed` | Starts an empty server, builds the data in `tools/src/seed_data.dart` through the API, and **replaces** `tools/paperless/export` |
| `schema` | Starts an empty server, and **replaces** `api_schema/paperless.json` with the parts of its API schema that are listed in `tools/src/api_schema.dart` |

- **Needs:** Docker with Compose 2.17 or later, on this computer or, on Windows, in the
  default WSL distribution. About 600 MB of memory, and 3.7 GB of disk space for the
  images. `test` needs packages.
- **Server:** plain HTTP on a free port of `127.0.0.1`. The users are `admin` and
  `reader`, both with the public password `satchel-test`.
- **Exit code:** that of the command or the tests, 130 after Ctrl+C, 64 for wrong usage,
  otherwise 1. Filtered runs may match no tests in one of the two passes.
- **Leaves behind:** the downloaded images. Containers, volumes and networks are deleted
  after success, failure and Ctrl+C. After a forced kill, they stay until a run at least
  two hours later, which deletes projects named `satchel-test-<time>-<random>` only.
- **Certificates:** `test` and `run` make them for `localhost` with the OpenSSL in the server's
  image, in a new folder named `satchel-certificates-...` in the temporary folder. It holds
  private keys, and is deleted at the end and after Ctrl+C. After a forced kill, it stays. The
  key of the authority is never saved, and only the tests trust it.
- **WSL:** kept awake until the tool ends.
- **Tests:** `test/tools/{api_schema,contract_guard,docker,export_files,synthetic_pdf,test_certificates,test_server}_test.dart`.

Commands that `test` and `run` start receive these variables:

| Variable | Holds |
|---|---|
| `SATCHEL_TEST_URL` | The server's address |
| `SATCHEL_TEST_SERVER` | The server's name, which its login page shows |
| `SATCHEL_TEST_ADMIN_TOKEN` | A token for `admin`, who can change everything |
| `SATCHEL_TEST_READER_TOKEN` | A token for `reader`, who sees only the export |
| `SATCHEL_TEST_CERTIFICATES` | The folder with the certificates |

**Never set these to a real server.** The contract tests upload and delete a document
with the admin token. They refuse an address that is not `http://127.0.0.1:<port>`, and a
server that does not show the name of a disposable server, such as the dev server. See
[the guard](design/specs/2026-11-30-dev-server.md#guard-for-the-contract-tests).

To reach the server from Android, use the port that `run` shows: `10.0.2.2:<port>` in an
emulator, or `adb reverse tcp:8000 tcp:<port>` and then `127.0.0.1:8000`.

### `tools/dev_server.dart`

A server for interactive work, filled with demo data on first use. Its data is kept. There
is one per computer, shared by all clones.

| Command | Does |
|---|---|
| `start` | Starts it with the data it has. The first time, or after a first start that did not finish, creates and fills it. Shows its address and users |
| `stop` | Stops it, and keeps the data |
| `reset` | **Deletes all its data**, and fills it again |
| `delete` | **Deletes it with all its data**. The images stay |
| `status` | Says whether it exists and runs, and shows its address and users |

- **Needs:** the same as `tools/test_server.dart`, and port 8010.
- **Server:** `http://127.0.0.1:8010`, with the users and password of the test server.
  Logins are not limited. The Compose project is `satchel-dev`.
- **From Android:** `10.0.2.2:8010` in an emulator, or
  `adb reverse tcp:8010 tcp:8010` and then `127.0.0.1:8010` on a phone.
- **After a restart of the computer or of WSL:** run `start` again.
- **After an update of paperless-ngx in `compose.yaml`:** `start` refuses data of another
  version. `reset` replaces it.
- **Exit code:** 0, 64 for wrong usage, otherwise 1. `status` gives 0 in every state.
- **Leaves behind:** containers, volumes and a network until `delete`, and an empty
  `satchel-dev-server.lock` in the temporary folder. The secret key is in the data volume.
- **WSL:** kept awake until `stop` by a `docker wait` in a terminal window of its own, which
  shows the address, users and password, passed on as `SATCHEL_NOTICE`. Closing the window
  can stop the server, and keeps the data. The terminal you ran `start` in can be closed.
  Each further `start` opens another window. All close with the server.
- **Tests:** `test/tools/{dev_server,seed_record}_test.dart`.
- **Design:** [dev server](design/specs/2026-11-30-dev-server.md),
  [findings](design/findings/2026-11-30-dev-server.md).

### `tools/paperless/compose.yaml`

The server: paperless-ngx with SQLite, and Valkey, both pinned by digest. Scheduled
tasks that could change the data are off. Use it through `tools/test_server.dart` and
`tools/dev_server.dart`, which set:

| Variable | Holds |
|---|---|
| `SATCHEL_PORT` | The port on `127.0.0.1` |
| `SATCHEL_SERVER_NAME` | The Compose project, shown as the server's name |
| `SATCHEL_SECRET_KEY` | A secret key, new for each server |
| `SATCHEL_LOGIN_LIMIT` | The rate limit for logins, such as `5/min` |
| `SATCHEL_ADMIN_USER`, `SATCHEL_ADMIN_PASSWORD` | The first user. Only for `seed`, because an import needs an empty server |

To update paperless-ngx: change the tag and digest, run `seed` and `schema`, run `test`, update the
version in `contract_test/versions_test.dart`, and record what changed in
`docs/design/findings`.

The shared code in `tools/src` is not run directly: `docker.dart` (finds Docker),
`paperless_server.dart` (a server), `test_server.dart` (the life of a disposable one),
`dev_server.dart` (the rules for the kept one), `seed_record.dart` (what made its data),
`server_name.dart` (reads a server's name), `paperless_api.dart` (a small client that does
not depend on the app), `api_schema.dart` (the saved schema), `test_certificates.dart`
(certificates for tests), `seed_data.dart` (the data), `synthetic_pdf.dart` (made-up PDFs, optionally with links, an outline and named destinations)
and `export_files.dart` (names exported files after document IDs).

## CI

| Workflow | Runs |
|---|---|
| [ci.yml](../.github/workflows/ci.yml) | Analyze and test, contract tests, and an Android build on pull requests and `main`. The iOS jobs run only when started by hand |
| [builds.yml](../.github/workflows/builds.yml) | Test builds for Android and Windows, to download. See below |
| [issue-link.yml](../.github/workflows/issue-link.yml) | Checks that a pull request links an issue. Dependabot is exempt |
| [links.yml](../.github/workflows/links.yml) | Local links on pull requests, external links weekly |

[.github/actions/flutter](../.github/actions/flutter/action.yml) installs the pinned
Flutter and packages. [dependabot.yml](../.github/dependabot.yml) proposes updates, except
for versions that Flutter sets.

### Test builds

`builds.yml` builds a release APK and a Windows app for x64 on `main` and on pull requests from
this repository. Pull requests from forks and Dependabot skip it, because they get no secrets. Its
checks are not required. `CONTRIBUTING.md` says how to download and install the builds.

- **Identity:** a test build has an ID, a name and data of its own, apart from those of a
  development build or a store release. Any test build can replace any other.
- **Commit:** the file name holds it. A pull request is built from its last commit.
- **Kept:** 7 days.
- **Comment:** on a pull request, the workflow links both builds in a comment, and updates that
  comment after each push. A build that failed links its run instead.
- **Without the secrets:** the Android job fails. The Windows job needs none.
- **Tests:** `test/tools/workflows_test.dart`. The jobs check the ID, signature, product name and
  files before the upload.
- **Design:** [spec](design/specs/2026-11-30-ci-builds.md),
  [findings](design/findings/2026-11-30-ci-builds.md).

| Variable | Holds |
|---|---|
| `SATCHEL_TEST_KEYSTORE` | Path of the keystore with the test key. Makes a release APK a test build. Needs the next one |
| `SATCHEL_TEST_KEYSTORE_PASSWORD` | Its password |
| `SATCHEL_TEST_BUILD` | `true` makes a Windows build a test build |

Without them, builds are as usual: the store ID, signed with your debug key. Build a release APK
without `--no-pub`.

### Setting up the test key

Android only updates an app when the new APK is signed with the same key as the old one. So CI
needs one key that stays the same. You make it once and save it on GitHub as two secrets:

| Secret | Holds |
|---|---|
| `TEST_KEYSTORE` | The key file, as text, because a secret cannot be a file |
| `TEST_KEYSTORE_PASSWORD` | The password of the key file |

These steps are for PowerShell on Windows, with Android Studio installed. You need to be an owner of
the repository on GitHub. Do not use a key that signs apps for a store.

**1. Make the key.** Run these three lines in the same PowerShell window:

    $key = "$HOME\satchel-test.p12"
    $keytool = "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"
    & $keytool -genkeypair -keystore $key -storetype PKCS12 -alias satchel-test -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Paperless Satchel test builds"

When asked, enter a long random password, such as one from a password manager, and enter it again. It
does not show while you type. Do not use a word: GitHub replaces the password with `***` in public
logs, and a word can be guessed from the text around it. You now have the file `satchel-test.p12` in your user folder.

**2. Back it up.** Save the file and the password somewhere safe, such as a password manager. GitHub
will not show them to you again.

**3. Copy the key as text.** In the same window, this puts it on the clipboard:

    [Convert]::ToBase64String([IO.File]::ReadAllBytes($key)) | Set-Clipboard

**4. Add the first secret.** On GitHub, open the repository, then Settings > Secrets and variables >
Actions, and click "New repository secret". Enter the name `TEST_KEYSTORE`, paste the clipboard into
the secret field, and click "Add secret".

**5. Add the second secret.** Click "New repository secret" again. Enter the name
`TEST_KEYSTORE_PASSWORD`, type the password from step 1 into the secret field, and click "Add secret".

**6. Check it.** In Actions > Builds, open the latest run and click "Re-run all jobs". If there is no
run yet, the next push to `main` or to a pull request starts one. "Android test build" should pass,
and the run should list an APK under Artifacts.

Then clear the clipboard, including its history if you use it (Windows key + V). Once the key is
backed up, you can delete `satchel-test.p12` from your user folder.

**To change only the password,** run the first two lines of step 1 again, then:

    & $keytool -storepasswd -keystore $key

Enter the old password, and the new one twice. The key stays the same, so installed test builds can
still be updated. Back the file up again, repeat step 3, and edit both secrets on GitHub: the file has
changed too.

**If you lose the key or someone else gets it,** repeat the steps. Delete the old `satchel-test.p12`
first, and edit the two secrets instead of adding them. Everyone with the test app must then uninstall
it before installing a new build, which deletes their accounts and data in it.

Anyone who can push to the repository can use the key.

## Not in the repository

The script that renders the app icon images from their SVG sources. See
[the icon sources](design/icon/README.md).
