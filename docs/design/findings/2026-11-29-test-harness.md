# Test harness

Pull request [#15](https://github.com/schtibal/paperless-satchel/pull/15).

- `IOOverrides` blocks `Socket` and `ServerSocket`, and `HttpOverrides` blocks HTTP. Dart
  offers no way to intercept `RawSocket` or `SecureSocket`.
- `flutter_test` replaces the HTTP client in widget tests with one that answers 400 to
  everything. That can hide a request, so the guard covers widget tests too.
- Code after an early `return` in release mode stays in the build. The pseudo-locale was
  found in a release APK for that reason. Creating the class inside a constant condition
  removes it. Checked by searching a release build made with the flag set, with a
  profile build, which must contain it, as the control.
- `flutter gen-l10n` ignores its command line when `l10n.yaml` exists. The pseudo-locale
  tool therefore runs it in a temporary project.
- `flutter test` without a path runs only `test/`, so contract tests do not run by
  accident. The network guard applies to `test/` only.
