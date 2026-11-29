# Project foundation

Written after the work, from issue [#1](https://github.com/schtibal/paperless-satchel/issues/1),
pull request [#4](https://github.com/schtibal/paperless-satchel/pull/4) and
[#11](https://github.com/schtibal/paperless-satchel/pull/11).

## Why

Everything else builds on one Flutter project with fixed versions and rules.

## What it must do

- Android and iOS are release targets. Windows is for development only.
- A fresh clone is ready after one command, with the same versions everywhere.
- The app is ready for translation from the start.

## Decisions

| Decision | Why |
|---|---|
| Application and bundle ID `io.github.schtibal.satchel` | Permanent once published. No `ngx` in it, because the project is independent and unofficial |
| Flutter pinned in `.github/flutter-version.txt`, and `pubspec.lock` committed | Local and CI builds match |
| Flutter, Gradle, the Android Gradle plugin and Kotlin change together | `flutter create` gives a tested combination. Dependabot ignores the last three |
| `material_ui` instead of `flutter/material.dart` | The old library is deprecated in Flutter 3.50 |
| `AppLocalizations.delegate` and `GlobalMaterialLocalizations.delegates` listed by hand | The generated list covers only the old Material library |
| Generated localization is committed; `*.g.dart` and `*.mocks.dart` are not | Reviewers see text changes, and the checks detect stale output |
| Layout `lib/core`, `lib/features/<feature>/{data,domain,presentation}`, `lib/shared` | DTOs stay in `data/`, and domain code has no platform dependencies |

## Open before a release

- Android release builds use the template's debug signing.
- Nothing has been run on an iOS device.
