# Plan: network layer

Issue: [#28](https://github.com/schtibal/paperless-satchel/issues/28).
Spec: [network layer](../specs/2026-11-30-network-layer.md).

One pull request. Each step was meant to start with a failing test. Tests and code were
written together instead, and checked by putting faults into the code.

1. **Packages.** `http`, `json_annotation`; for development `json_serializable`. Commit
   `pubspec.lock`. `INTERNET` in the main Android manifest, with a test in `test/platform`.
2. **Errors.** `lib/core/network/api_errors.dart`: sealed, without details that could be
   private.
3. **Client.** `lib/core/network/api_client.dart`: builds addresses, sets headers, time limit,
   cancelling, status to error. `http_client.dart`: the real client, without redirects, with
   an optional trust setting. Tests with a fake client: addresses, sub-path, each error, and
   that a redirect receives no second request.
4. **Pages.** `lib/core/network/result_page.dart`.
5. **Server check and login.** `lib/core/network/server_api.dart`.
6. **Providers.** `lib/core/network/network_providers.dart`: the client of an account, and the
   accounts whose token was refused. Logging out closes the client; logging in clears the
   report. `AccountStatus` counts logins for that. `lib/core/retry.dart` and `main.dart` turn
   off retries.
7. **Documents.** `lib/features/documents/{data,domain}`: a list entry, its DTO, and reading a
   page, as the first user of the client.
8. **Schema.** `dart tools/test_server.dart schema` saves the parts that DTOs use in
   `api_schema/`. A test compares the DTOs with it, and a contract test compares it with the
   server.
9. **Contract tests.** `contract_test/app_client_test.dart`: check, login, wrong login, page,
   no permission, not found, refused token, timeout. The login limit is in
   `login_limit_test.dart`, which uses it up.
10. **HTTPS.** `tools/test_server.dart` makes the certificates and passes on their folder as
    `SATCHEL_TEST_CERTIFICATES`. `contract_test/https_test.dart` starts a proxy on
    `127.0.0.1`: valid, expired, self-signed, wrong host, a CA that is not trusted, and a
    redirect to a second server, which must receive nothing.
11. **Documents.** `docs/tools.md`, `CONTRIBUTING.md`, `docs/design/README.md`, findings.

## Risks

- Certificate errors differ between platforms. Contract tests run on Windows and, in CI, on
  Linux. Android is checked by hand with the login screen (#30), iOS not yet.
- The private keys of a test run are on disk during the run. They are deleted with it, and
  are only trusted by its tests.
- A time limit that is too short fails on slow servers. It is one constant.
