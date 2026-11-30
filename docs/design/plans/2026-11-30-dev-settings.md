# Plan: a server for development builds

Issue: [#23](https://github.com/schtibal/paperless-satchel/issues/23).
Spec: [a server for development builds](../specs/2026-11-30-dev-settings.md).

One pull request. No new packages. Tests first with empty stubs, seen failing, then the code.

1. **Prefill.** `lib/features/login/presentation/login_prefill.dart`: `devPrefill(server, username)`,
   and the provider uses it outside release builds. Tests: `login_prefill_test.dart`. The password is
   filled in for the dev server only, and its port, users and password match those in `tools/src`.
2. **Files.** `dev/example.json`, `dev/launch.example.json`, `.gitignore`. Tests in
   `test/tools/dev_files_test.dart`: git ignores the local files, the examples hold known settings and
   example addresses only, and the app reads no setting for a token or a password.
3. **Android.** Debug and profile builds get the ID ending in `.dev` and the name Satchel Dev. Checked by
   building them.
4. **Release.** `builds.yml` builds with marked settings and looks for them in the app.
   `test/tools/workflows_test.dart` checks that both jobs do. Checked locally with a debug or profile
   build that has the settings, and a release build that does not.
5. **Device.** A development build with the settings of the dev server on an emulator: form filled in,
   login, rebuild, still logged in.
6. **Records.** `docs/tools.md`, `CONTRIBUTING.md`, the README of the records, findings.

## Risks

- Development builds on Android become a new app, so their accounts are added again.
- An own server is checked by hand, by whoever has one.
