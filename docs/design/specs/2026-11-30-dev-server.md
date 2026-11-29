# Dev server

Issue: [#22](https://github.com/schtibal/paperless-satchel/issues/22).
Plan: [dev server](../plans/2026-11-30-dev-server.md).
Findings: [dev server](../findings/2026-11-30-dev-server.md).
Builds on the [test server](2026-11-29-test-server.md).

## Why

Interactive work needs a server whose data stays. The test server is deleted after each
run. Once a second server exists, the contract tests must not write to the wrong one.

## Commands

`dart tools/dev_server.dart <command>`:

| Command | No server | Not completely filled | Filled |
|---|---|---|---|
| `start` | Creates and fills it | Deletes it, and fills a new one | Starts it with its data |
| `stop` | Says so | Stops it | Stops it, keeps the data |
| `reset` | Creates and fills it | Deletes it, and fills a new one | Deletes **all its data**, and fills a new one |
| `delete` | Says so | Deletes it | Deletes **all its data** |
| `status` | Says so | Says so | Running or stopped, version, address |

- `start` and `status` show the address, the users and the password.
- With Docker inside WSL, Windows opens a window that stays until the server stops. It says
  that this is the demo server of Paperless Satchel, shows the same details, and says what
  closing it does.
- Commands other than `status` run one at a time on a computer, so that a second `start`
  does not delete what a first one is filling.
- There is one dev server per computer, shared by all clones of the repository.
- Nothing asks for confirmation. `reset` and `delete` are asked for by name.

## When something is wrong

| Situation | Behavior |
|---|---|
| The first start failed or was interrupted | No record of completion exists, so it is not used as it is |
| `reset` or `delete` is interrupted | The record is deleted first, so what remains is not used as it is |
| Data of another paperless-ngx version | `start` changes nothing, says so, and suggests `reset` |
| The record is unreadable | The same. The data is not deleted |
| Docker fails while the record is read | An error. This is not taken for a missing record |
| Containers are deleted, the volumes remain | The data is found, and `start` uses it |
| Another program uses the port | `start` says so before it starts the server |

## Guard for the contract tests

Every file in `contract_test/` first passes these checks, in this order:

1. The address is `http://127.0.0.1:<port>`, and nothing more.
2. `SATCHEL_TEST_SERVER` holds the name of a disposable server. The name of the dev server
   is not one.
3. The server at that address shows this name on its login page. The request carries no
   token.

The tokens are not available to tests before that. Requests never go through a proxy, or
follow a redirect.

It protects against mistakes, such as a wrong setting, an old setting, or a tunnel to a
real server on this computer. It does not protect against someone who gives a real server
the name of a test server.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| The record of completion and the secret key are in the data volume | A file on the computer | They exist exactly as long as the data, and no file holds the key. Anyone who can read the volume can read the data anyway |
| The record is read without starting the server | Asking the running server | A newer version would already have changed the data |
| Another version is refused | Letting it migrate | Test data should match what the pinned version creates. A migration cannot be undone |
| `docker wait`, started detached, keeps WSL awake | A process ID in a file, a service in WSL | It ends by itself when the server stops, and its window can say what it is for. Running services do not keep WSL awake |
| Started by hand after a restart of the computer | A restart policy | Nothing would start WSL at that time |
| The name is the app title, set in the Compose file | A file in the server, asking Docker | The check uses the same address as the tests. A real server does not show such a name by accident |
| The checks are in `flutter_test_config.dart` | A call in each test file | A new file cannot forget it |
| Port 8010 | 8000 | 8000 is often in use, also by paperless-ngx itself |
| Logins are not limited | The default limit | Repeated logins are normal in development. A contract test covers the limit |

## Limits

- Audit log and scheduled tasks are off, as for the test server.
- Work that the server has queued, such as an upload in progress, is lost when it stops.
- The demo data is the export of the tests for now, with its own setting.
- Plain HTTP only.

## Done when

A fresh clone reaches a working data set with `start`, changes survive `stop` and `start`,
`reset` brings back the demo data, and the contract tests refuse to run against the dev
server.
