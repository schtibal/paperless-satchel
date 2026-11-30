# Plan: login screen

Issue: [#30](https://github.com/schtibal/paperless-satchel/issues/30).
Spec: [login screen](../specs/2026-11-30-login-screen.md).

One pull request, on top of the app shell (#29). No new packages. For each step: tests with empty
stubs, seen failing for the expected reason, then the code.

1. **Storing.** `AccountStore.add` deletes what it wrote when it fails, and puts back an earlier
   token. `normalizeServerUrl` refuses ports that do not exist.
2. **Login.** `lib/features/login/data/login_service.dart`: check, login, store, with cancelling.
   Tests: the order, what is sent in each case, and that nothing is stored after an error or a cancel.
3. **Messages.** `lib/features/login/presentation/login_messages.dart`: a text for each error.
4. **Form.** `lib/features/login/presentation/login_form.dart`: fields, warning, running, cancel,
   errors. `login_prefill.dart`.
5. **Pages.** The login page gets the form, and `add_account_page.dart` is new. The router allows
   what is below the first page of a state. The account menu gets "Add account".
6. **Whole app.** Widget tests with real storage and a fake server: log in, restart, log out, log in
   again, second account, cancelled second account, the same account again. They join parts whose
   tests were seen failing, so they were checked by putting faults into the code.
7. **Device.** `integration_test/login_test.dart` against a fake server on the device. By hand: a
   disposable test server from an emulator.
8. **Records.** README, findings, `CONTRIBUTING.md`, screenshots.

## Risks

- A phone with a server over HTTPS is checked by the user.
- Autofill depends on the device. Tests only see what the fields offer it.
- `integration_test/login_test.dart` deletes all accounts on the device it runs on, like
  `storage_test.dart`.
