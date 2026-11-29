# Plan: dev server

Issue: [#22](https://github.com/schtibal/paperless-satchel/issues/22).
Spec: [dev server](../specs/2026-11-30-dev-server.md).

Each step starts with a failing test.

1. **Shared server.** Move what starts, fills and deletes a server from
   `tools/src/test_server.dart` to `tools/src/paperless_server.dart`, with an optional
   secret key, and the project name passed on as `SATCHEL_SERVER_NAME`. What is only for
   disposable servers stays. `compose.yaml`: `PAPERLESS_APP_TITLE`.
2. **Guard.** `contract_test/support/guard.dart` (the checks), `server.dart` (settings and
   clients, only available after the checks) and `contract_test/flutter_test_config.dart`.
   `tools/test_server.dart` sets `SATCHEL_TEST_SERVER`. `PaperlessApi` never uses a proxy.
   Tests: `test/tools/contract_guard_test.dart`, without a network.
3. **Docker.** `Docker.run` gets an input, and `Docker.keepAwakeUntilStopped` is new. Both
   start programs, so they are checked in step 8, apart from the command for the window
   (`test/tools/docker_test.dart`).
4. **Record.** `tools/src/seed_record.dart`: version and secret key as text, parsed
   strictly. Reads the pinned version from `compose.yaml`.
   Test: `test/tools/seed_record_test.dart`.
5. **Dev server.** `tools/src/dev_server.dart`: the rules in the spec's table, over a small
   interface that a fake implements in tests. Test: `test/tools/dev_server_test.dart`,
   including a failure at each step of filling.
6. **Tool.** `tools/dev_server.dart`: arguments, lock, output, exit codes.
7. **Documents.** `docs/tools.md`, `CONTRIBUTING.md`, `docs/design/README.md`, the level
   name in `tools/doctor.dart`, findings.
8. **On a real server.** Each command; a change survives `stop` and `start`, an idle stop of
   WSL, and deleted containers; a killed first start; another version; a used port; the
   guard against the dev server, and against a disposable one with a wrong name; and all
   contract tests. No terminal may be open in WSL.

## Risks

- A fault in finding the state deletes data. Only a record that is certainly missing leads
  to deletion, and only `satchel-dev` is ever deleted.
- The login page could change in a later paperless-ngx. Then all contract tests fail, and
  none runs unguarded.
- A restart of the computer cannot be tested by a tool. It is tested by hand, or listed as
  not tested.
