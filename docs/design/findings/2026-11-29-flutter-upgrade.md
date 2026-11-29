# Upgrade to Flutter 3.50.1

Issue [#10](https://github.com/schtibal/paperless-satchel/issues/10), pull request
[#11](https://github.com/schtibal/paperless-satchel/pull/11).

| Tool | Before | After |
|---|---|---|
| Flutter | 3.47.7 | 3.50.1 |
| Gradle | 9.3.1 | 9.5.0 |
| Android Gradle plugin | 9.1.0 | 9.3.1 |
| Kotlin | 2.4.0 | 2.4.20 |

- The versions come from the app template of Flutter 3.50.1. Dependabot had proposed newer
  ones ([#6](https://github.com/schtibal/paperless-satchel/pull/6),
  [#7](https://github.com/schtibal/paperless-satchel/pull/7),
  [#9](https://github.com/schtibal/paperless-satchel/pull/9)), which were closed.
- `flutter/material.dart` is deprecated. The generated localization delegates still cover
  only the old library, so the app lists those of `material_ui`. A test covers this.
- Two Flutter versions can be installed side by side. Put the pinned one first on the
  `PATH`, and set `satchel.flutterSdk` for the pre-push hook.
- `flutter build apk --release --no-pub` fails after a debug build, because the plugin
  list still names `integration_test`. Without `--no-pub` it works.

Debug builds were run on Windows and an Android emulator.
