import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/search/presentation/search_box.dart';
import 'package:paperless_satchel/features/tags/domain/arrange_tags.dart';
import 'package:paperless_satchel/features/tags/domain/tag_sort.dart';
import 'package:paperless_satchel/features/tags/domain/tags_mode.dart';
import 'package:paperless_satchel/features/tags/presentation/all_tags_notifier.dart';
import 'package:paperless_satchel/features/tags/presentation/tag_cloud.dart';
import 'package:paperless_satchel/features/tags/presentation/tag_row.dart';
import 'package:paperless_satchel/features/tags/presentation/tag_sort_button.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_content.dart';
import 'package:paperless_satchel/features/tags/presentation/tags_mode_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/steady_list.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// All tags, as a list or as a cloud.
class TagsPage extends ConsumerStatefulWidget {
  const TagsPage({required this.accountId, required this.onOpen, super.key});

  final String accountId;

  /// Shows the documents of the tag with an ID.
  final void Function(int id) onOpen;

  @override
  ConsumerState<TagsPage> createState() => _TagsPageState();
}

/// What the arranged tags depend on.
typedef _Arranged = ({List<DocumentTag> items, String text, TagSort sort});

class _TagsPageState extends ConsumerState<TagsPage> {
  final _scrolling = ScrollController(keepScrollOffset: false);
  final _input = TextEditingController();
  final _inputFocus = FocusNode();

  /// Of the list.
  String _text = '';
  TagSort _sort = const TagSort();

  /// Another one for each change of search or order.
  int _arrangement = 0;

  _Arranged? _shownFor;
  List<DocumentTag> _shown = const [];

  @override
  void initState() {
    super.initState();
    _input.addListener(_onInput);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  @override
  void dispose() {
    _scrolling.dispose();
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  AllTagsNotifier get _notifier =>
      ref.read(allTagsNotifierProvider(widget.accountId).notifier);

  /// Requests the list again if the search has it already.
  void _refresh() {
    if (!mounted) return;
    if (!ref.read(allTagsNotifierProvider(widget.accountId)).loading) {
      _notifier.retry();
    }
  }

  void _onInput() {
    // It also says when only the selection has changed.
    if (_input.text == _text) return;
    setState(() {
      _text = _input.text;
      _arrangement++;
    });
  }

  void _sortBy(TagSort sort) {
    if (sort == _sort) return;
    setState(() {
      _sort = sort;
      _arrangement++;
    });
  }

  void _open(DocumentTag tag) {
    // Back must not bring the keyboard.
    _inputFocus.unfocus();
    widget.onOpen(tag.id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(allTagsNotifierProvider(widget.accountId));
    // Null until it is known what the user has chosen.
    final mode = ref.watch(tagsModeNotifierProvider).value;
    final isList = mode == TagsMode.list;

    // Around the scaffold, which scrolls it when the status bar of iOS is tapped.
    return PrimaryScrollController(
      controller: _scrolling,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: isMenuPanelHidden(context, ref)
              ? const ShowMenuButton()
              : null,
          title: Text(l10n.menuTags),
          actions: [
            if (mode != null)
              IconButton(
                icon: Icon(isList ? Icons.cloud_outlined : Icons.view_list),
                tooltip: isList ? l10n.showTagCloud : l10n.showTagList,
                onPressed: () => _choose(mode.other),
              ),
            TagSortButton(sort: _sort, onSelected: isList ? _sortBy : null),
          ],
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SearchBox(
                controller: _input,
                focus: _inputFocus,
                hint: l10n.searchTags,
                enabled: isList,
              ),
            ),
            Expanded(
              child: mode == null
                  ? Center(
                      child: CircularProgressIndicator(
                        semanticsLabel: l10n.loading,
                      ),
                    )
                  : TagsContent(
                      state: state,
                      onRetry: _notifier.retry,
                      child: _tags(state, mode),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// Null if there are none to show.
  Widget? _tags(WholeListState<DocumentTag> state, TagsMode mode) {
    final isList = mode == TagsMode.list;
    final shown = _arranged((
      items: state.items,
      text: isList ? _text : '',
      sort: isList ? _sort : const TagSort(),
    ));
    if (shown.isEmpty) return null;
    if (!isList) {
      return TagCloud(tags: shown, controller: _scrolling, onOpen: _open);
    }
    return SteadyList(
      items: shown,
      idOf: (tag) => tag.id,
      arrangement: _arrangement,
      rowHeight: TagRow.height(context),
      controller: _scrolling,
      rowOf: (tag) => TagRow(tag: tag, onOpen: () => _open(tag)),
    );
  }

  List<DocumentTag> _arranged(_Arranged wanted) {
    if (wanted != _shownFor) {
      _shownFor = wanted;
      _shown = arrangeTags(wanted.items, text: wanted.text, sort: wanted.sort);
    }
    return _shown;
  }

  Future<void> _choose(TagsMode mode) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = AppLocalizations.of(context).settingNotSaved;
    try {
      await ref.read(tagsModeNotifierProvider.notifier).choose(mode);
    } on Exception {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }
}
