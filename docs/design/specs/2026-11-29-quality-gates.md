# Quality gates

Written after the work, from issues [#2](https://github.com/schtibal/paperless-satchel/issues/2),
[#12](https://github.com/schtibal/paperless-satchel/issues/12) and
[#16](https://github.com/schtibal/paperless-satchel/issues/16), and pull requests
[#5](https://github.com/schtibal/paperless-satchel/pull/5),
[#13](https://github.com/schtibal/paperless-satchel/pull/13) and
[#17](https://github.com/schtibal/paperless-satchel/pull/17).

## Why

Broken changes must not reach `main`, and contributors should find out before CI does.

## What it must do

- The pre-push hook and CI run the same checks.
- CI also builds for Android, and can build for iOS and run a smoke test there.
- Every pull request links an issue. Dependabot is exempt.
- `main` accepts only squash merges of pull requests whose required checks pass.
  Nobody can bypass this.

## Decisions

| Decision | Why |
|---|---|
| Check scripts in Dart | They run the same on Windows, macOS and Linux |
| No approvals required | There is one maintainer |
| Branches need not be up to date before merging | It would force a new CI run for each merge |
| External links are never a required check | Another site being down must not block merging |
| Actions pinned to commits, with read-only permissions | Limits what a compromised action can do |
| The smoke test is retried once, only after a timeout | It sometimes hangs. A failing test must stay visible |
| iOS jobs run only when started by hand | They made CI much slower while iOS was not in use |

Required checks: Analyze and test, Android build, iOS build, iOS smoke test, Issue link,
Local links. Job names are part of the ruleset, so renaming a job needs a change there.

## Consequences

- The paused iOS jobs count as passed, so **CI does not notice changes that break iOS**.
  To resume them, remove their `if` lines in `ci.yml`. Run them by hand when a plugin is
  added.
- "Contract tests" is not required yet. It should first pass several times, because
  it depends on outside image registries.

Findings: [ruleset](../findings/2026-11-29-ruleset.md),
[iOS smoke test](../findings/2026-11-29-ios-smoke-test.md).
