# Biometric lock

Issue: [#34](https://github.com/schtibal/paperless-satchel/issues/34).
Plan: [biometric lock](../plans/2026-12-01-biometric-lock.md).
Findings: [biometric lock](../findings/2026-12-01-biometric-lock.md).

## Why

Someone who holds an unlocked phone can read every document in the app. An option asks for a face, a
fingerprint or the screen lock first.

## What it must do

- **One lock for the app,** not one for each account. Off by default.
- **Turning it on** prompts for the authentication. It stays off when that fails or is cancelled.
  Turning it off does not prompt: the app is unlocked then.
- **Login page and settings page** have the same switch, shown only when the device has a screen lock
  or the lock is on. The page for adding another account does not.
- **The slider** on the settings page says when to require it. It can be moved once the lock is on.
  Moving it to Never turns the lock off.

| Setting | Locks at a start of the app | Locks when coming back from the background |
|---|---|---|
| On activate | Yes | Yes, also after the screen was off |
| On startup, the default once it is on | Yes | No |
| 5 or 30 minutes, 4 or 12 hours, 1 or 3 days, 1 week | When that time has passed | When that time has passed |
| Never, the default until it is on | No | No |

- Times count from when the app was last hidden, and also across restarts. When that moment is not known,
  or is in the future because the clock was changed, the app locks.
- When Android ends the app in the background, coming back is a start.

## While it is locked

- A lock page covers everything, with dialogs and menus. Below it, nothing can be seen, tapped, focused
  or read out. The page below keeps its place.
- It prompts by itself once, and has a button to prompt again. Back leaves the app,
  which does not keep its place then.
- **No screen lock on the device any more:** the app stays locked and says so. It can be unlocked once the
  device has a screen lock again.
- **Other fingers or faces on the device:** whoever can unlock the device can unlock the app. The lock
  does not notice a change.
- No data is lost in any of these cases.

## While it is on

- The app switcher shows no content. The app covers itself when it loses the focus, on Android not in
  split screen. Android 13 and later also save no picture of it. Before that, the user cannot make
  screenshots either.
- Coming back, the app is covered until it has decided whether to lock.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| No "Always" | One that also locks after the app merely lost focus | Decided by the user. It would prompt very often |
| Stay locked without a screen lock | Turn the lock off | Decided by the user. Whoever removed it would see the documents |
| A gate in front of the app | A key that only an authentication releases | The issue asks for a lock. Databases are encrypted already, and a key could be lost with a change of biometrics. Files are #48, and can use the same `DeviceAuth` |
| One lock for the app | One for each account | The account menu shows all accounts |
| A cover over the router | Routes and redirects | Covers dialogs too, and keeps the page below |
| The switch prompts at once, also on the login page | Prompt after the login | One switch, and no state that waits for a login |
| General wording on Android | Name face or fingerprint | `local_auth` does not say which one is enrolled there. The prompt of the system offers the right one |
| Cover on Android when the focus is lost | Only no saved picture | The switcher shows the live window |
| `local_auth` | Own native code | From the Flutter team, for Android, iOS and Windows |

## Later

Securing cached files with the same authentication (#48, now [encrypted cached files](2026-12-01-encrypted-files.md)), and a lock for each account.

## Done when

The app cannot be used without unlocking whenever the settings ask for it, tested on a real Android
phone. The phone test is for a person with one.
