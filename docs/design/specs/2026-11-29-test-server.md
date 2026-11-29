# Test server

Written after the work, from issue [#14](https://github.com/schtibal/paperless-satchel/issues/14) and
pull request [#21](https://github.com/schtibal/paperless-satchel/pull/21).

## Why

Fakes repeat our assumptions about paperless-ngx. Contract tests check them against a
real server, and show what an upgrade changes.

## What it must do

- Each run creates a server, fills it with known data, and deletes it, whatever happens.
- It works with Docker on the computer, and with Docker inside WSL on Windows.
- Only this computer can reach it. All data is made up.
- Tests do not disturb each other.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| A fresh server for each run | A shared one | Every run starts from the same state |
| A committed export, imported at start | Building the data through the API each time | Faster, and it keeps IDs |
| The export is built by a script | Editing an export by hand | The script can be read and repeated |
| Exported files named after document IDs | The server's names | Those come from titles, which can be too long or unusual for some file systems |
| Images pinned by digest | Tags | A tag can change |
| Reads use a limited user, writes use the admin | One user | The reader does not see what write tests create, so both can run at the same time |
| A free port chosen on the host | A fixed port | Several runs can exist at once |
| Copying files with `docker compose cp` | Mounting folders | Works the same through WSL |
| A separate test client in `tools/src` | The app's client | There was none, and the data should not depend on the app |
| Abandoned servers deleted after two hours, by name and age | Deleting all older ones | Another run may be in progress |

## Limits

- The tests check the server, not the app, until the network layer exists.
- Plain HTTP only. Certificates, and a server behind a TLS proxy, are not tested.
- Nothing yet stops the tests from running against a real server set by hand. See
  [#22](https://github.com/schtibal/paperless-satchel/issues/22).

Findings: [paperless-ngx](../findings/2026-11-29-paperless-ngx.md),
[Docker in WSL](../findings/2026-11-29-docker-in-wsl.md).
