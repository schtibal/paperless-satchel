import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_state.dart';
import 'package:paperless_satchel/features/documents/presentation/thumbnail.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The document browser.
class DocumentsPage extends ConsumerWidget {
  const DocumentsPage({required this.accountId, super.key});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: isMenuPanelHidden(context, ref)
            ? const ShowMenuButton()
            : null,
        title: Text(l10n.menuDocuments),
        actions: const [AccountMenuButton()],
      ),
      body: DocumentsState(
        accountId: accountId,
        builder: (context, documents) {
          if (documents.isEmpty) {
            return DocumentsMessage(text: l10n.noDocuments);
          }
          return isWide(context)
              ? _grid(context, documents)
              : _list(context, documents);
        },
      ),
    );
  }

  Widget _list(BuildContext context, List<DocumentSummary> documents) {
    return ListView.builder(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      itemCount: documents.length,
      itemBuilder: (context, index) => _ListItem(
        accountId: accountId,
        document: documents[index],
        onTap: () => _open(context, documents[index]),
      ),
    );
  }

  Widget _grid(BuildContext context, List<DocumentSummary> documents) {
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisExtent: 220 + MediaQuery.textScalerOf(context).scale(48),
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
      ),
      itemCount: documents.length,
      itemBuilder: (context, index) => _GridItem(
        accountId: accountId,
        document: documents[index],
        onTap: () => _open(context, documents[index]),
      ),
    );
  }

  void _open(BuildContext context, DocumentSummary document) =>
      context.go(AppPaths.document(accountId, document.id));
}

class _ListItem extends StatelessWidget {
  const _ListItem({
    required this.accountId,
    required this.document,
    required this.onTap,
  });

  final String accountId;
  final DocumentSummary document;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 60,
              child: Thumbnail(accountId: accountId, document: document),
            ),
            const SizedBox(width: 16),
            Expanded(child: _Summary(document)),
          ],
        ),
      ),
    );
  }
}

class _GridItem extends StatelessWidget {
  const _GridItem({
    required this.accountId,
    required this.document,
    required this.onTap,
  });

  final String accountId;
  final DocumentSummary document;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Thumbnail(accountId: accountId, document: document),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: _Summary(document),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title and date.
class _Summary extends StatelessWidget {
  const _Summary(this.document);

  final DocumentSummary document;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          document.title,
          style: theme.textTheme.bodyLarge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          MaterialLocalizations.of(context).formatShortDate(document.created),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
