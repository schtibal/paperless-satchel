# Dev server

Issue [#22](https://github.com/schtibal/paperless-satchel/issues/22). Measured on Windows 11
with Docker Engine inside WSL, as described in
[Docker in WSL](2026-11-29-docker-in-wsl.md), and paperless-ngx 3.5.1. No WSL terminal was
open.

## Keeping WSL awake

`wsl.exe --exec docker wait <container>`, started detached from Dart:

| Test | Result |
|---|---|
| Container running, no detached program | WSL had stopped when checked 75 seconds later |
| The same, with it, idle for 80 seconds | WSL kept running |
| Dev server started, tool and its shell ended, idle for 150 seconds | The server answered |
| Container stopped | The program had ended 4 seconds later |
| Program killed | WSL stopped by itself within two minutes |

It appears as two `wsl.exe` processes.

**It has a terminal window.** An earlier check looked for a window of `wsl.exe` and found none,
because the window belongs to Windows Terminal. List the windows instead. What the program
writes appears in that window, also when it is started detached. A check of the text
through UI Automation:

| Started with | Window | Text |
|---|---|---|
| Detached `wsl.exe` | Titled with the path of `wsl.exe` | Shown |
| `cmd /c start <title>` | Titled | Shown |

The first is used, and the text sets the title.

## Data

A tag was added to the demo data, and looked for after each step:

| Step | Result |
|---|---|
| `stop`, `start` | Kept |
| WSL stopped by itself, `start` | Kept |
| Containers deleted, volumes not, `start` | Kept |
| Record changed to another version | `start` refused, and suggested `reset` |
| Port used by another program on Windows | `start` and `reset` refused, data kept |
| A second command while one runs | Refused |
| `reset` | Demo data only |
| Tool killed during the first start, and killed again after the server was healthy | Seen as not filled completely both times. The next `start` filled a new one |
| Contract tests while the dev server runs | Passed. The dev server still had its 12 documents for the reader |
| `delete` | No container, volume or network left |

The first start took 32 seconds with the images present.

## Guard

All contract test files refused to load with the dev server's address, with its own name,
with a well-formed name of a test server, and without a name; with an address elsewhere;
without settings; and with a test server and a wrong name. With the right settings, all
passed.

## paperless-ngx

- `PAPERLESS_APP_TITLE` is shown on the login page to anyone.
- `/logo` is served to anyone too, but only for a configured logo (read).
- The server logs no requests, so its log cannot show that none was sent.

## Not tested

- A restart of the computer.
- That the guard sends nothing before its checks, other than in unit tests.
- Proxy settings with a real proxy. A unit test checks that they are ignored.
- Data made by a real other version. The record was changed instead.
- Ctrl+C during a first start. The tool was killed instead.
- An interrupted `reset` or `delete`. A unit test checks their order.
- The window's text with the dev server itself. It was read with another container.
- Closing the window by hand. Its process was killed instead.
- An emulator, and a phone. An emulator reached a test server in the same way before.
- Docker on this computer instead of inside WSL, where `docker wait` is not needed.
- `start` from a second clone.
- `tools/test_server.dart seed`, which uses the changed Compose file and moved code.
