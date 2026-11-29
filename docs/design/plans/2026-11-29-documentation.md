# Plan: documentation of tools and work

Issue: [#24](https://github.com/schtibal/paperless-satchel/issues/24).
Spec: [documentation](../specs/2026-11-29-documentation.md).

1. `test/support/tool_docs.dart`: finds what must be documented and compares it with
   the headings and settings in `docs/tools.md`. Its own tests prove that it catches a
   missing tool, a missing setting and a stale entry.
2. `test/tools/tool_docs_test.dart`: those tests, and one that checks the repository.
3. `docs/tools.md`: one heading per file, holding its path in backticks.
4. Specs and findings for merged work, from the issues, pull requests and code.
5. Rules in `docs/design/README.md`, `CONTRIBUTING.md` and the pull request template.

What counts as a tool:

- `tools/*.dart` (each is a program; shared code is in `tools/src`)
- files in `hooks/`
- Compose files in `tools/`
- names starting with `SATCHEL_` in tools, hooks, the app and the contract tests

Risk: a tool outside these places is not noticed. Reviewers still have to look.
