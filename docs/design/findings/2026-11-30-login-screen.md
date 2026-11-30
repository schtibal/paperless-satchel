# Login screen

Issue [#30](https://github.com/schtibal/paperless-satchel/issues/30). Android emulator, debug build,
and a disposable paperless-ngx 3.5.1 over plain HTTP, reached at `10.0.2.2`.

- Checked by hand with input from `adb`: a path that is not paperless-ngx, a wrong password, HTTPS on
  a port without TLS, a login, five restarts that stayed logged in, opening "Add account" and going
  back, a logout, and a login again. The password was not in the Flutter log.
- `integration_test/login_test.dart` passes on the emulator. In it, `enterText` for a field that had
  been disabled lost its text until the field was tapped first. By hand, the field could be changed.
- A cancel that was sent twice crashed the form. Found by a test that failed first.
- `AutofillGroup` asks the device to save what was typed when it goes away. It is set not to, and the
  device is asked once the server has accepted the login.
- `Uri` accepts port 0, ports above 65535, and encodes spaces in a host. `normalizeServerUrl` refuses
  them.
- `uiautomator dump` can fail and leave the last file. Delete it first, or an old screen is checked.
- The emulator's floating keyboard toolbar can cover buttons.

## Unexplained

Once, after a restart of the app, the emulator's screen was black. Android reported that the app did
not respond, and then that the system did not. Until the emulator was started cold, the screen stayed
black, with its status bar. It did not happen again in five restarts and the tests after that. The
cause was not found. The status bar points to the emulator.

## Not tested

- A phone, a server over HTTPS from a device, iOS, and a release build.
- Whether a password manager offers and saves logins.
- A screen reader.
- Cancelling a login, and adding a second account, on a device. Widget tests cover both.
- A server in a sub-path, and two-factor login.
