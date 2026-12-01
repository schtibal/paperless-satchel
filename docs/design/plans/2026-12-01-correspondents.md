# Plan: correspondents page

Issue: [#55](https://github.com/schtibal/paperless-satchel/issues/55).
Spec: [correspondents](../specs/2026-12-01-correspondents.md).

One pull request. No new packages. For each step: tests with empty stubs, seen failing for the expected
reason, then the code.

1. **Text.** `core/text/fold.dart`: lower case, without diacritics. Pure, tested.
2. **Domain.** `features/correspondents/domain/`: `correspondent.dart` (ID, name, count, date of the last
   document), `correspondent_filter.dart` (name, count from and to, date from and to), `correspondent_sort.dart`
   (key, direction, comparison, `ordering` for the server), `arrange.dart` (filter and sort). Tests: diacritics,
   case, equal values, no date in both directions, combined filters.
3. **Storage.** Table `correspondents` in the account database, version 3 with a migration, and
   `drift_schemas/account_v3.sql`. Setting `correspondents_complete`. Tests: data kept, saved schema.
4. **Repository.** `data/correspondent_dto.dart`, `data/correspondents_repository.dart`: cached,
   first page, whole list, saving as it arrives, deletion only after a consistent list. Tests: first and further
   pages, changed, deleted, failed, moved between pages, a database of each account, removed account.
5. **State.** `presentation/correspondents_notifier.dart`: the list, what is loading, what failed, filter and
   sort, retry. Tests: cache first, fetched again, cancelled after a change, disposed and logged out.
6. **Widgets.** `correspondent_row.dart`, `correspondents_list.dart` (keeps the place), `correspondents_page.dart`,
   `correspondents_notice.dart`, `filter_dialog.dart`, `sort_button.dart`. Tests: the list, loading, filter, sort,
   each message, both layouts. `text_size.dart` and the message of a page move to `shared/`.
7. **Routes.** `correspondents_routes.dart`, and the documents of one correspondent in `documents_routes.dart`.
   `DocumentsQuery` (account and correspondent) becomes the key of the document providers. Tests: back keeps
   place, filter and sort; the viewer opens and closes to the right list.
8. **Names.** `names_provider.dart` uses the device as described in the spec.
9. **Contract tests.** Fields, sort orders, documents of one correspondent.
10. **Checks by hand.** Throwaway phone and tablet emulators with a disposable server, network off.
    Windows was only built. Screenshots.
11. **Records.** Findings, README, a link from the changed specs.

## Risks

- Keeping the place while rows are added above must not stop a drag or a fling.
- Leaving the page, logging out or another account during the rest of the list must not write to a closed
  database or to the wrong account.
