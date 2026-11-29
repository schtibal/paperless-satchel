# Documentation of tools and work

Issue: [#24](https://github.com/schtibal/paperless-satchel/issues/24).
Plan: [documentation](../plans/2026-11-29-documentation.md).

## Why

The design folders were empty after the first features were merged. Decisions and
measurements were spread over issues, pull requests and code comments, where a new
contributor would not find them.

## What it must do

- One reference, [docs/tools.md](../../tools.md), describes every developer tool and
  every `SATCHEL_` setting.
- A test fails when the reference misses one, or describes a file that is gone.
- Merged work has specs and findings, marked as written afterwards.
- The rules for later work are where contributors look: the design README,
  `CONTRIBUTING.md` and the pull request template.

## Decisions

| Decision | Rejected | Why |
|---|---|---|
| One file for all tools | A README in each folder | Easier to search and to check |
| Test the presence of each entry | Test its content | Only a reviewer can judge whether an entry is right |
| No plans for finished work | Plans written afterwards | They would only repeat the code |
| Findings say what was not tested | Only results | Untested claims have been mistaken for results |

## Done when

Every tool is in the reference, the test proves it, and each merged feature has a
spec.
