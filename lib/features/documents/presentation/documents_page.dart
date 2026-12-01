import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_paths.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_button.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/page_message.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The document browser.
class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({
    required this.accountId,
    this.correspondentId,
    super.key,
  });

  final String accountId;

  /// Only documents of this correspondent.
  final int? correspondentId;

  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  final _scrolling = DocumentsScrollController();

  DocumentsQuery get _query =>
      DocumentsQuery(widget.accountId, correspondentId: widget.correspondentId);

  @override
  void dispose() {
    _scrolling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = _view();
    final correspondentId = widget.correspondentId;
    final menuHidden = isMenuPanelHidden(context, ref);
    // In every view, so that changing it fetches nothing.
    final names = DocumentNames(
      correspondents:
          ref.watch(correspondentNamesProvider(_query)).value ?? const {},
      tags: ref.watch(documentTagsProvider(_query)).value ?? const {},
    );

    // Around the scaffold, which scrolls it when the status bar of iOS is tapped.
    return PrimaryScrollController(
      controller: _scrolling,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: menuHidden && correspondentId != null ? 96 : null,
          leading: correspondentId == null
              ? (menuHidden ? const ShowMenuButton() : null)
              : Row(
                  children: [
                    if (menuHidden) const ShowMenuButton(),
                    BackButton(onPressed: _close),
                  ],
                ),
          title: Text(
            correspondentId == null
                ? l10n.menuDocuments
                : ref
                          .watch(
                            correspondentNameProvider((
                              accountId: widget.accountId,
                              correspondentId: correspondentId,
                            )),
                          )
                          .value ??
                      l10n.menuDocuments,
          ),
          actions: [
            if (view != null)
              DocumentsViewButton(view: view, onSelected: _choose),
            const AccountMenuButton(),
          ],
        ),
        body: view == null
            ? Center(
                child: CircularProgressIndicator(semanticsLabel: l10n.loading),
              )
            : DocumentsState(
                query: _query,
                builder: (context, list) => list.documents.isEmpty
                    ? PageMessage(text: l10n.noDocuments)
                    : DocumentsBrowser(
                        accountId: widget.accountId,
                        list: list,
                        names: names,
                        view: view,
                        controller: _scrolling,
                        onOpen: (document) =>
                            context.go(_query.document(document.id)),
                        onMore: () => ref
                            .read(documentsNotifierProvider(_query).notifier)
                            .fetchMore(),
                        onRetry: () => ref
                            .read(documentsNotifierProvider(_query).notifier)
                            .retryMore(),
                      ),
              ),
      ),
    );
  }

  void _close() =>
      context.go(AppPaths.menuEntry(widget.accountId, AppPaths.correspondents));

  bool get _isLandscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  /// Null until it is known what the user has chosen.
  DocumentsView? _view() {
    final chosen = ref.watch(documentsViewNotifierProvider);
    if (chosen.isLoading) return null;
    return chosen.value?.of(landscape: _isLandscape) ??
        DocumentsView.standard(wide: isWide(context));
  }

  Future<void> _choose(DocumentsView view) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = AppLocalizations.of(context).settingNotSaved;
    try {
      await ref
          .read(documentsViewNotifierProvider.notifier)
          .choose(view, landscape: _isLandscape);
    } on Exception {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }
}
