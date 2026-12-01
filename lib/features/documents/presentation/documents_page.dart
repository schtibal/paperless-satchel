import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_button.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_view_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The document browser.
class DocumentsPage extends ConsumerStatefulWidget {
  const DocumentsPage({required this.accountId, super.key});

  final String accountId;

  @override
  ConsumerState<DocumentsPage> createState() => _DocumentsPageState();
}

class _DocumentsPageState extends ConsumerState<DocumentsPage> {
  final _scrolling = DocumentsScrollController();

  @override
  void dispose() {
    _scrolling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final view = _view();
    // In every view, so that changing it fetches nothing.
    final names = DocumentNames(
      correspondents: _known(
        ref.watch(correspondentNamesProvider(widget.accountId)),
      ),
      tags: _known(ref.watch(documentTagsProvider(widget.accountId))),
    );

    // Around the scaffold, which scrolls it when the status bar of iOS is tapped.
    return PrimaryScrollController(
      controller: _scrolling,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: isMenuPanelHidden(context, ref)
              ? const ShowMenuButton()
              : null,
          title: Text(l10n.menuDocuments),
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
                accountId: widget.accountId,
                builder: (context, documents) => documents.isEmpty
                    ? DocumentsMessage(text: l10n.noDocuments)
                    : DocumentsBrowser(
                        accountId: widget.accountId,
                        documents: documents,
                        names: names,
                        view: view,
                        controller: _scrolling,
                        onOpen: (document) => context.go(
                          AppPaths.document(widget.accountId, document.id),
                        ),
                      ),
              ),
      ),
    );
  }

  bool get _isLandscape =>
      MediaQuery.orientationOf(context) == Orientation.landscape;

  /// Null until it is known what the user has chosen.
  DocumentsView? _view() {
    final chosen = ref.watch(documentsViewNotifierProvider);
    if (chosen.isLoading) return null;
    return chosen.value?.of(landscape: _isLandscape) ??
        DocumentsView.standard(wide: isWide(context));
  }

  /// Null while [names] are on the way. Nothing is known after a failure.
  static Map<int, T>? _known<T>(AsyncValue<Map<int, T>> names) =>
      names.value ?? (names.isLoading ? null : const {});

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
