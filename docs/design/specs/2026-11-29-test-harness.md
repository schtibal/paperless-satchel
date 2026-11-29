# Test harness

Written after the work, from issue [#3](https://github.com/schtibal/paperless-satchel/issues/3) and
pull request [#15](https://github.com/schtibal/paperless-satchel/pull/15).

## Why

Rules that only reviewers enforce are forgotten. The harness was built before any
feature, so that features start within the rules.

## What it must do

- Tests in `test/` cannot use the network. The app needs a server, but most tests do
  not: they use fakes, so they are fast, work offline and can produce any error. Tests
  that need a real server are in `contract_test/`.
- Layers: `domain/` imports no Flutter, Drift, HTTP, `data/` or `presentation/`.
  `presentation/` imports no DTOs. DTO classes stay in `data/*_dto.dart`. No feature
  imports the `data/` of another.
- User-facing text comes from the localization files.
- Widget tests can set the locale and the text direction.
- Each guard has a test proving that it catches a violation.

## Decisions

| Decision | Why |
|---|---|
| Rules read the syntax tree through `package:analyzer` | Text searches miss relative imports and find words in comments |
| Raw and secure sockets are banned in `lib/` by a rule | Dart cannot intercept them in tests |
| A generated pseudo-locale, with every message in square brackets | Text without brackets did not come from the localization files. Longer text exposes overflow |
| The pseudo-locale class is created inside `if (!kReleaseMode)` | Otherwise release builds contain it |
| `FakeMethodChannel` only | Fakes for secure storage and app directories come with the plugins they replace, in [#18](https://github.com/schtibal/paperless-satchel/issues/18) |

## Limits

- The text rule sees literals, not text held in a variable.
- The socket rule covers `lib/`, not packages the app uses.

Findings: [test harness](../findings/2026-11-29-test-harness.md).
