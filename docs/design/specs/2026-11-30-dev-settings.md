# A server for development builds

Issue: [#23](https://github.com/schtibal/paperless-satchel/issues/23).
Plan: [a server for development builds](../plans/2026-11-30-dev-settings.md).
Findings: [a server for development builds](../findings/2026-11-30-dev-settings.md).
Builds on the [dev server](2026-11-30-dev-server.md) and the [login screen](2026-11-30-login-screen.md).

## Why

Typing the address of a server at each fresh install takes time. Putting it in the code, or a password
in a file, could publish it.

## Settings

| Setting | Holds |
|---|---|
| `SATCHEL_DEV_SERVER` | The address that the login form starts with |
| `SATCHEL_DEV_USERNAME` | The username that it starts with |

- They are passed with `--dart-define-from-file=dev/local.json`. This file is ignored by git, and is a
  copy of `dev/example.json`.
- There is no setting for a token or a password, because settings are compiled into the app. A password
  is typed once. The login is then kept in secure storage.
- The password is filled in for the dev server only: plain HTTP, port 8010, on `127.0.0.1`, `localhost`
  or `10.0.2.2`, with the user `admin` or `reader`. That password is public.
- A login to an account that exists already is filled in from the account, as before.
- Release builds ignore the settings and do not contain them. CI builds its release builds with marked
  settings, and fails if it finds them, or the password of the dev server, in the app.

## Separate installs

| Android build | ID ends in | Name |
|---|---|---|
| Debug and profile | `.dev` | Satchel Dev |
| Release for tests, from CI | `.test` | Satchel Test |
| Release | nothing | Paperless Satchel |

- The release ID does not change.
- The first development build after this is a new app on the device, without the accounts of the
  earlier one. That one stays installed until it is removed.
- iOS: decided when its builds resume. Windows: a development build and a local release build still
  share their data. Only the builds from CI are apart.

## Launch profiles

`dev/launch.example.json` has one for each server: the dev server from an emulator, the dev server from
Windows or a phone, and an own server with `dev/local.json`. Contributors copy it to
`.vscode/launch.json`, which git ignores, because it may hold personal settings.

## Safety

- HTTPS certificates are verified in development too. Plain HTTP is allowed only as far as the network
  layer allows it. Nothing here changes either.
- A real server is used with a separate paperless-ngx user with view-only permissions. Writing is tested
  on the dev server. `CONTRIBUTING.md` says so.

## Rejected

- A setting for the password of any server: it would be in the app file, and in the local file.
- A committed `.vscode/launch.json`: it would be changed by each contributor.
- A server menu in the app: more code, and it would have to be kept out of release builds too.

## Done when

A development build can log in to either server, stays logged in after a rebuild, and neither the
repository nor a release build contains a contributor's settings.
