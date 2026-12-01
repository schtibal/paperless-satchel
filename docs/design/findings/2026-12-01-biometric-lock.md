# Biometric lock

Issue [#34](https://github.com/schtibal/paperless-satchel/issues/34). local_auth 3.0.2, Flutter 3.50.1.
Tried on an emulator with Android API 37, gesture navigation and a PIN, with a debug build and a
disposable test server. "Read" means that it comes from a package's source, and was not tried.

## Android

- **The app switcher shows the live window** when it is opened from the app.
  `setRecentsScreenshotEnabled(false)` hides only the saved picture: a document was readable. The app now
  also covers itself when it loses the focus. With both, neither the live window nor the saved picture
  showed content.
- Losing the focus includes the notification shade and dialogs of the system. The app is blank behind
  them, and not locked. In split screen it is not covered, because it would be unreadable beside another
  app. `isInMultiWindowMode` says so.
- **The back gesture reached the page below the lock** and closed a document there. Page transitions listen
  to it themselves, and all observers that want it get it. While locked, the app tells Android that Flutter
  does not handle Back, so the gesture leaves the app.
- Leaving with Back ended the activity, and coming back started the app anew, without its place. Leaving
  with Home keeps it.
- `local_auth` needs a `FragmentActivity` and, for Android 8 and older, an AppCompat theme (read). AppCompat
  comes with the plugin. The app starts with both.
- `getAvailableBiometrics` says weak or strong, not face or fingerprint (read).

## Windows

- **`local_auth_windows` 2.0.2 did not compile** with Visual Studio 18: its deprecated coroutine header is
  an error there (STL1011). `windows/CMakeLists.txt` sets
  `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` for that plugin. A debug build works with it.

## Flutter

- `LockState` is also a class of Flutter's widgets. The app's is `AppLockState`.
- In a widget test, a platform message that nothing answers is never answered. A test that awaited
  `SystemNavigator.pop` hung.

## Checked by hand

| What | Result |
|---|---|
| Turn on with the PIN, on the login page | On |
| On startup: Home and back | Not locked |
| On startup: restart | Prompts by itself |
| Cancel the prompt | Stays locked, says so |
| Back while locked | Leaves. Coming back prompts |
| On activate: Home and back, with a document open | Prompts. After the PIN, the same document |
| On activate: screen off and on | Prompts |
| Notification shade | Not locked |
| 5 minutes: hidden, process ended, started at once | Not locked |
| PIN removed from the device | Stays locked, says so |
| PIN set again | Unlocks |
| Back gesture, not locked | Closes the document, as before |

## Not tested

- **A real Android phone,** which the issue asks for, and any fingerprint or face: the emulator had a PIN
  only.
- Times that pass on a device. They are covered by tests with a fixed clock.
- Android older than 37, so also the AppCompat theme on Android 8, and `FLAG_SECURE` before Android 13.
- Split screen on a device.
- A prompt that takes the app to the background, as older versions of Android do. Covered by a test.
- iOS: nothing was built or run. The switcher, Face ID and the text for it are untried.
- The lock on Windows. The app switcher of Windows is not covered.
- The Windows build in CI, which uses another version of Visual Studio.
