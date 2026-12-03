import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notice.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_refresher.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/features/saved_views/presentation/view_icons.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/page_message.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The documents of a saved view, with its rules, order and display mode.
class ViewPage extends ConsumerStatefulWidget {
  const ViewPage({required this.accountId, required this.viewId, super.key});

  final String accountId;
  final int viewId;

  @override
  ConsumerState<ViewPage> createState() => _ViewPageState();
}

class _ViewPageState extends ConsumerState<ViewPage> {
  final _scrolling = DocumentsScrollController();

  DocumentsQuery get _query =>
      DocumentsQuery(widget.accountId, viewId: widget.viewId);

  DocumentsAddress get _address => DocumentsAddress(_query);

  @override
  void dispose() {
    _scrolling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = ref.watch(
      savedViewsNotifierProvider(widget.accountId)
          .select((state) => state.byId(widget.viewId)),
    );
    final mode = view?.documentsView ?? DocumentsView.compact;

    return DocumentsRefresher(
      query: _query,
      // Around the scaffold, which scrolls it when the status bar of iOS is
      // tapped.
      child: PrimaryScrollController(
        controller: _scrolling,
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: isMenuPanelHidden(context, ref)
                ? const ShowMenuButton()
                : null,
            title: view == null
                ? null
                : Row(
                    children: [
                      Icon(viewIcon(view.icon)),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          view.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
          body: DocumentsState(
            query: _query,
            describe: (error) => switch (error) {
              UnknownFilterRuleException() => l10n.savedViewUnknownRule,
              ViewGoneException() => l10n.savedViewGone,
              _ => null,
            },
            builder: (context, list) => list.documents.isEmpty
                ? PageMessage(text: l10n.noDocuments)
                : DocumentsWithNotice(
                    query: _query,
                    list: list,
                    child: _browser(list, mode),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _browser(DocumentsList list, DocumentsView mode) {
    // In every mode, so that the rows can show them.
    final names = DocumentNames(
      correspondents:
          ref.watch(correspondentNamesProvider(_query)).value ?? const {},
      tags: ref.watch(documentTagsProvider(_query)).value ?? const {},
    );
    DocumentsNotifier notifier() =>
        ref.read(documentsNotifierProvider(_query).notifier);

    return DocumentsBrowser(
      accountId: widget.accountId,
      list: list,
      names: names,
      view: mode,
      controller: _scrolling,
      onOpen: (document) => context.go(_address.document(document.id)),
      onMore: () => notifier().fetchMore(),
      onRetry: () => notifier().retryMore(),
      onRefresh: () => notifier().refresh(),
    );
  }
}
