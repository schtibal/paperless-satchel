import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/features/correspondents/presentation/all_correspondents_notifier.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_items.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/tag_line.dart';
import 'package:paperless_satchel/features/search/domain/matching.dart';
import 'package:paperless_satchel/features/search/presentation/search_section.dart';
import 'package:paperless_satchel/features/tags/presentation/all_tags_notifier.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

/// How many results a section shows at first.
const _shownAtFirst = 5;

/// The kinds of results, in order.
enum SearchKind { documents, tags, correspondents }

/// Retrieves the tags and correspondents of an account, and keeps them, as long as
/// the widget of [ref] is there.
void keepSearchLists(WidgetRef ref, String accountId) {
  ref
    ..watch(allTagsNotifierProvider(accountId).select((_) => null))
    ..watch(allCorrespondentsNotifierProvider(accountId).select((_) => null));
}

/// What a search found.
class SearchResults extends ConsumerStatefulWidget {
  const SearchResults({
    required this.accountId,
    required this.text,
    required this.collapsed,
    required this.onToggle,
    required this.onDocument,
    required this.onAllDocuments,
    required this.onTag,
    required this.onCorrespondent,
    super.key,
  });

  final String accountId;

  /// At least as long as a search has to be.
  final String text;

  /// The sections whose results are hidden.
  final Set<SearchKind> collapsed;

  /// Hides the results of a section, or shows them again.
  final void Function(SearchKind kind) onToggle;

  final void Function(DocumentSummary document) onDocument;
  final VoidCallback onAllDocuments;
  final void Function(int id) onTag;
  final void Function(int id) onCorrespondent;

  @override
  ConsumerState<SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends ConsumerState<SearchResults> {
  /// The sections that show all their results.
  final _all = <SearchKind>{};

  @override
  Widget build(BuildContext context) {
    return Material(
      child: CustomScrollView(
        // The status bar of iOS scrolls the documents.
        primary: false,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          _documents(),
          _tags(),
          _correspondents(),
          SliverPadding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.paddingOf(context).bottom,
            ),
          ),
        ],
      ),
    );
  }

  Widget _section(
    SearchKind kind, {
    required String name,
    required int? found,
    required int itemCount,
    required Widget Function(int index) itemBuilder,
    required List<Widget> after,
  }) => SearchSection(
    title: found == null
        ? name
        : AppLocalizations.of(context).searchSection(name, found),
    expanded: !widget.collapsed.contains(kind),
    onToggle: () => widget.onToggle(kind),
    itemCount: itemCount,
    itemBuilder: itemBuilder,
    after: after,
  );

  Widget _documents() {
    final l10n = AppLocalizations.of(context);
    final provider = documentsNotifierProvider(
      DocumentsQuery(widget.accountId, text: widget.text),
    );
    final state = ref.watch(provider);
    // Not what was there before an error.
    final list = state.isLoading || state.hasError ? null : state.value;
    final documents = list?.documents ?? const [];
    final total = list == null ? null : list.total ?? documents.length;

    return _section(
      SearchKind.documents,
      name: l10n.menuDocuments,
      found: total,
      itemCount: min(documents.length, _shownAtFirst),
      itemBuilder: (index) => DocumentCompactRow(
        accountId: widget.accountId,
        document: documents[index],
        onTap: () => widget.onDocument(documents[index]),
      ),
      after: [
        if (state.isLoading)
          SearchProgress(label: l10n.loading)
        else if (state.error case final error?)
          SearchMessage(
            text: _isConnection(error)
                ? l10n.documentsErrorConnection
                : l10n.documentsErrorOther,
            onRetry: () => ref.invalidate(provider),
          )
        else if (total == 0)
          SearchMessage(text: l10n.noDocumentsMatch)
        else if (total != null)
          SearchMoreButton(
            text: l10n.searchShowDocuments(total),
            onPressed: widget.onAllDocuments,
          ),
      ],
    );
  }

  Widget _tags() {
    final l10n = AppLocalizations.of(context);
    final provider = allTagsNotifierProvider(widget.accountId);

    return _names(
      SearchKind.tags,
      ref.watch(provider),
      name: l10n.menuTags,
      none: l10n.noTagsMatch,
      incomplete: l10n.tagsIncomplete,
      nameOf: (tag) => tag.name,
      idOf: (tag) => tag.id,
      titleOf: (tag) => TagLine(tags: [tag]),
      icon: Icons.sell_outlined,
      onSelect: (tag) => widget.onTag(tag.id),
      onRetry: () => ref.read(provider.notifier).retry(),
    );
  }

  Widget _correspondents() {
    final l10n = AppLocalizations.of(context);
    final provider = allCorrespondentsNotifierProvider(widget.accountId);

    return _names(
      SearchKind.correspondents,
      ref.watch(provider),
      name: l10n.menuCorrespondents,
      none: l10n.noSearchCorrespondents,
      incomplete: l10n.correspondentsIncomplete,
      nameOf: (correspondent) => correspondent.name,
      idOf: (correspondent) => correspondent.id,
      titleOf: (correspondent) => Text(
        correspondent.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      icon: Icons.person_outline,
      onSelect: (correspondent) => widget.onCorrespondent(correspondent.id),
      onRetry: () => ref.read(provider.notifier).retry(),
    );
  }

  Widget _names<T>(
    SearchKind kind,
    WholeListState<T> state, {
    required String name,
    required String none,
    required String incomplete,
    required String Function(T item) nameOf,
    required int Function(T item) idOf,
    required Widget Function(T item) titleOf,
    required IconData icon,
    required void Function(T item) onSelect,
    required VoidCallback onRetry,
  }) {
    final l10n = AppLocalizations.of(context);
    final found = matchingNames(
      state.items,
      widget.text,
      nameOf: nameOf,
      idOf: idOf,
    );
    final all = _all.contains(kind) || found.length <= _shownAtFirst;

    return _section(
      kind,
      name: name,
      found: found.isEmpty && !state.complete ? null : found.length,
      itemCount: all ? found.length : _shownAtFirst,
      itemBuilder: (index) => ListTile(
        leading: Icon(icon),
        title: titleOf(found[index]),
        onTap: () => onSelect(found[index]),
      ),
      after: [
        if (!all)
          SearchMoreButton(
            text: l10n.searchShowAll(found.length),
            onPressed: () => setState(() => _all.add(kind)),
          ),
        // What is on the device is enough, if that is all.
        if (state.complete) ...[
          if (found.isEmpty) SearchMessage(text: none),
        ] else if (state.loading)
          SearchProgress(label: l10n.loadingMore)
        else
          SearchMessage(
            text: switch (state.error) {
              final error? when _isConnection(error) =>
                l10n.documentsErrorConnection,
              _ => incomplete,
            },
            onRetry: onRetry,
          ),
      ],
    );
  }

  static bool _isConnection(Object error) =>
      error is NoConnectionException || error is RequestTimeoutException;
}
