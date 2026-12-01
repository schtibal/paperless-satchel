# Plan: biometric lock

Issue: [#34](https://github.com/schtibal/paperless-satchel/issues/34).
Spec: [biometric lock](../specs/2026-12-01-biometric-lock.md).

One pull request. One new package: `local_auth`. No migration: the app database has a table for
settings. For each step: tests with empty stubs, seen failing for the expected reason, then the code.

1. **Period.** `lib/core/lock/lock_period.dart`: the settings, their durations, and what is saved.
   A saved value that is unknown counts as On activate.
2. **Storage.** `AccountStore.setting` and `setSetting` for settings of the app. Survive logout, removal
   and a restart.
3. **Device.** `lib/core/lock/device_auth.dart`: available or not, and the prompt. The only file that
   imports `local_auth`, with a rule in `test/support/source_rules.dart`.
   `lib/core/lock/app_privacy.dart`: the channel for the app switcher.
4. **State.** `lib/core/lock/lock_notifier.dart`: period, locked or not, turning on and off, hidden and
   shown again, unlocking. Tests with a fixed clock: every period at a start and when coming back,
   unknown and future moments, failed and cancelled prompts, a prompt that hides the app itself.
5. **Gate and lock page.** `lib/features/lock/presentation/`, put around the router in `lib/app.dart`.
   Widget tests: nothing below can be tapped, focused or read out, the place is kept, back, dialogs,
   the cover, the first prompt, no screen lock.
6. **Switch, slider, settings page.** `lib/features/settings/presentation/`, which replaces the
   placeholder of the settings. The switch on the login page. Texts in the ARB file, layout tests.
7. **Android and iOS.** `FlutterFragmentActivity`, `USE_BIOMETRIC`, an AppCompat theme, the channel in
   `MainActivity.kt`; `NSFaceIDUsageDescription`. Tests in `test/platform/`.
8. **Checks by hand.** Emulator with a PIN: each kind of setting, cancelling, app switcher, back gesture,
   screen lock removed, process ended. Windows build. The fingerprint is for a real phone.
9. **Records.** Findings, README of the records, and the files that `builds.yml` expects. No tool changes.

## Risks

- The prompt of the system can hide the app itself, which must not lock it again.
- The router handles Back below the cover. The gate has to be asked first, and Flutter must not get the
  gesture of Android.
- Changing the activity class and theme affects every Android version. The start is checked on an
  emulator.
- iOS cannot be tried: no Mac and no iPhone.
