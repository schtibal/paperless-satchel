# A server for development builds

Issue [#23](https://github.com/schtibal/paperless-satchel/issues/23). Windows 11, an Android emulator, and
the dev server.

- Without the condition on `kReleaseMode`, release builds with marked settings contained the address, the
  username and the password of the dev server: in `libapp.so` of all three Android architectures, and in
  `data/app.so` on Windows. With it, they contained none. `tools/release_check.dart` found the first and
  passed the second.
- Dart keeps this text as one byte per character in all four files, so a plain search finds it. The tool
  first looks for text that must be there, so that a compressed or wrong file does not pass.
- Android, read with `aapt2`: debug and profile builds have the ID ending in `.dev` and the name Satchel Dev.
  The release ID and name are as before.
- On the emulator, a debug build with the settings of the dev server showed address, username and
  password. It logged in as the user `reader`. A build with another username, installed over it, was
  still logged in. It was installed next to the earlier development build.
- A profile build made with `--dart-define-from-file=dev/example.json` contains the address in that file.
- A contributor's own server was tried by hand, and works.
- One Windows release build failed, and passed when repeated. Its output was not kept, so the cause is
  not known. The check then read the file of an older build. CI starts without one.

## Not tested

- The launch profiles in VS Code. Their file is checked as JSON only.
- A development build on a phone, and the form on Windows.
- The changed workflow on GitHub.
