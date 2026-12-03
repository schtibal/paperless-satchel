# Design records

- `specs/`: what a feature must do, and why
- `plans/`: how it will be built
- `findings/`: what we learned from investigations
- `icon/`: the app icon sources

Name files `YYYY-MM-DD-topic.md`. A spec and its plan have the same topic, and link to
each other and to the issue. Records of work before
[#24](https://github.com/schtibal/paperless-satchel/issues/24) were written afterwards, and
have no plans.

## Rules

- Write the spec, then the plan, before the code. Small ones can be a few lines. Features,
  tools, test facilities, CI changes and architecture decisions need them.
- Not needed for typo fixes, formatting, dependency updates, and bug fixes that change
  no decision. Say so in the pull request.
- Add findings in the same pull request: what was measured, how, and what was not tested.
- When the work departs from its records, update them in the same pull request. A later
  change of decision gets a new record, linked from the old one.
- Describe each developer tool in [docs/tools.md](../tools.md).
- Records are public: no server addresses, tokens, personal details or real documents.

## Records

| Topic | Spec | Plan | Findings |
|---|---|---|---|
| Project foundation | [spec](specs/2026-11-29-project-foundation.md) | | [Flutter upgrade](findings/2026-11-29-flutter-upgrade.md) |
| Quality gates | [spec](specs/2026-11-29-quality-gates.md) | | [ruleset](findings/2026-11-29-ruleset.md), [iOS smoke test](findings/2026-11-29-ios-smoke-test.md) |
| Test harness | [spec](specs/2026-11-29-test-harness.md) | | [findings](findings/2026-11-29-test-harness.md) |
| Test server | [spec](specs/2026-11-29-test-server.md) | | [paperless-ngx](findings/2026-11-29-paperless-ngx.md), [Docker in WSL](findings/2026-11-29-docker-in-wsl.md) |
| App icon | [spec](specs/2026-11-29-app-icon.md) | | |
| Documentation | [spec](specs/2026-11-29-documentation.md) | [plan](plans/2026-11-29-documentation.md) | |
| Dev server | [spec](specs/2026-11-30-dev-server.md) | [plan](plans/2026-11-30-dev-server.md) | [findings](findings/2026-11-30-dev-server.md) |
| Network layer | [spec](specs/2026-11-30-network-layer.md) | [plan](plans/2026-11-30-network-layer.md) | [API answers](findings/2026-11-30-api-answers.md) |
| App shell | [spec](specs/2026-11-30-app-shell.md) | [plan](plans/2026-11-30-app-shell.md) | [go_router](findings/2026-11-30-go-router.md) |
| Login screen | [spec](specs/2026-11-30-login-screen.md) | [plan](plans/2026-11-30-login-screen.md) | [findings](findings/2026-11-30-login-screen.md) |
| Builds to download from CI | [spec](specs/2026-11-30-ci-builds.md) | [plan](plans/2026-11-30-ci-builds.md) | [findings](findings/2026-11-30-ci-builds.md) |
| A server for development builds | [spec](specs/2026-11-30-dev-settings.md) | [plan](plans/2026-11-30-dev-settings.md) | [findings](findings/2026-11-30-dev-settings.md) |
| Main navigation and document layout | [spec](specs/2026-11-30-navigation.md) | [plan](plans/2026-11-30-navigation.md) | [findings](findings/2026-11-30-navigation.md) |
| Thumbnails and their cache | [spec](specs/2026-12-01-thumbnails.md) | [plan](plans/2026-12-01-thumbnails.md) | [findings](findings/2026-12-01-thumbnails.md) |
| Document viewer | [spec](specs/2026-12-01-document-viewer.md) | [plan](plans/2026-12-01-document-viewer.md) | [findings](findings/2026-12-01-document-viewer.md) |
| Biometric lock | [spec](specs/2026-12-01-biometric-lock.md) | [plan](plans/2026-12-01-biometric-lock.md) | [findings](findings/2026-12-01-biometric-lock.md) |
| Encrypted cached files | [spec](specs/2026-12-01-encrypted-files.md) | [plan](plans/2026-12-01-encrypted-files.md) | [findings](findings/2026-12-01-encrypted-files.md) |
| The collapsible menu in narrow windows | [spec](specs/2026-12-01-narrow-menu.md) | [plan](plans/2026-12-01-narrow-menu.md) | [findings](findings/2026-12-01-narrow-menu.md) |
| Views of the document browser | [spec](specs/2026-12-01-document-views.md) | [plan](plans/2026-12-01-document-views.md) | [findings](findings/2026-12-01-document-views.md) |
| Correspondents page | [spec](specs/2026-12-01-correspondents.md) | [plan](plans/2026-12-01-correspondents.md) | [findings](findings/2026-12-01-correspondents.md) |
| More documents while scrolling | [spec](specs/2026-12-01-more-documents.md) | [plan](plans/2026-12-01-more-documents.md) | [findings](findings/2026-12-01-more-documents.md), [time limit of its contract test](findings/2026-12-02-contract-test-time.md) |
| Search | [spec](specs/2026-12-02-search.md) | [plan](plans/2026-12-02-search.md) | [findings](findings/2026-12-02-search.md) |
| Tags page | [spec](specs/2026-12-02-tags-page.md) | [plan](plans/2026-12-02-tags-page.md) | [findings](findings/2026-12-02-tags-page.md) |
| Accounts and storage | [spec](specs/2026-11-29-accounts-storage.md) | [plan](plans/2026-11-29-accounts-storage.md) | [storage packages](findings/2026-11-29-storage-packages.md) |
| Metadata kept for use offline | [spec](specs/2026-12-03-offline-metadata.md) | [plan](plans/2026-12-03-offline-metadata.md) | [findings](findings/2026-12-03-offline-metadata.md) |
| Refresh the document list | [spec](specs/2026-12-03-refresh-documents.md) | [plan](plans/2026-12-03-refresh-documents.md) | [findings](findings/2026-12-03-refresh-documents.md) |
| The accounts icon in the menu | [spec](specs/2026-12-03-accounts-in-menu.md) | [plan](plans/2026-12-03-accounts-in-menu.md) | [findings](findings/2026-12-03-accounts-in-menu.md) |
| Saved views in the main menu | [spec](specs/2026-12-04-sidebar-views.md) | [plan](plans/2026-12-04-sidebar-views.md) | [findings](findings/2026-12-04-saved-views.md) |
| The dashboard | [spec](specs/2026-12-04-dashboard.md) | [plan](plans/2026-12-04-dashboard.md) | [findings](findings/2026-12-04-dashboard.md), [saved views](findings/2026-12-04-saved-views.md) |
| Links, outline and search in the PDF viewer | [spec](specs/2026-12-04-pdf-links.md) | [plan](plans/2026-12-04-pdf-links.md) | [findings](findings/2026-12-04-pdf-links.md) |
