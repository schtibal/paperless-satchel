# Docker in WSL

Windows 11, WSL 3.0.5 with Ubuntu 24.04 and systemd, Docker Engine 29.10.1, Compose 5.8.1.

## WSL stops when idle

| Test, with no WSL terminal open | Result |
|---|---|
| Server started with `docker compose up`, then nothing | WSL was stopped at the first check, 22 seconds later. The server could not be reached when tried after six minutes |
| Server started by the tool, idle for three minutes | WSL kept running, and the server answered |
| Tool killed by force | Its WSL processes ended within 5 seconds, and WSL had stopped 35 seconds after the kill |

Running containers and systemd services do not keep WSL awake. A program started from
Windows does. The tool starts `wsl.exe --exec cat`, which ends when the tool does,
because its input closes.

**An open WSL terminal hides this.** A first test seemed to show that WSL stays awake,
because a terminal was open. Check for `wsl.exe` processes before such a test.

## Other results

- A port published on `127.0.0.1` inside WSL can be reached from Windows.
- `wsl.exe --cd <Windows path>` sets the folder, so that relative paths work unchanged.
- Environment variables reach WSL only when `WSLENV` names them.
- An Android emulator reaches the server at `10.0.2.2:<port>`, and at `127.0.0.1:8000`
  after `adb reverse`.
- Ctrl+C during startup and during a run deletes the server. A test that sends Ctrl+C
  must first allow it in its own process, or the programs it starts ignore it.

## Not tested

- A real phone.
- WSL settings that turn off the idle shutdown.
- A distribution other than Ubuntu 24.04, or mirrored networking.
- Docker Desktop, and Docker on macOS. Docker on Linux is tested by CI.
