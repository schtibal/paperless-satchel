import 'dart:async';
import 'dart:math';

import 'package:flutter/semantics.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/dashboard/presentation/related_sheet.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';
import 'package:paperless_satchel/features/documents/presentation/document_items.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_browser.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/documents/presentation/field_names_provider.dart';
import 'package:paperless_satchel/features/documents/presentation/field_texts.dart';
import 'package:paperless_satchel/features/documents/presentation/names_provider.dart';
import 'package:paperless_satchel/features/saved_views/domain/display_field.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/features/saved_views/presentation/view_icons.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// How many documents a section shows when the view does not say.
const _defaultPageSize = 10;

const _cardWidth = 200.0;

/// A saved view on the dashboard: its first documents, as the view shows them.
class ViewSection extends ConsumerWidget {
  const ViewSection({
    required this.accountId,
    required this.view,
    required this.user,
    this.count,
    super.key,
  });

  final String accountId;
  final SavedView view;
  final ServerUser user;

  /// How many documents the view has, if that is known from elsewhere.
  final int? count;

  DocumentsQuery get _query => DocumentsQuery(accountId, viewId: view.id);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final state = ref.watch(documentsNotifierProvider(_query));
    final total = state.value?.total ?? count;

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  Icon(viewIcon(view.icon), color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(
                      header: true,
                      label: total == null
                          ? view.name
                          : l10n.savedViewWithCount(view.name, total),
                      excludeSemantics: true,
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              view.name,
                              style: theme.textTheme.titleMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (total != null) ...[
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                l10n.savedViewCount(total),
                                style: theme.textTheme.labelLarge?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    // Gives way with large text, leaving room for the name.
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth / 3,
                    ),
                    child: TextButton(
                      onPressed: () => unawaited(
                        context.push(AppPaths.view(accountId, view.id)),
                      ),
                      child: Text(
                        l10n.dashboardShowAll,
                        semanticsLabel: l10n.dashboardShowAllOf(view.name),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          switch (state) {
            AsyncValue(:final value?) when !state.hasError => _documents(
              context,
              ref,
              value,
            ),
            AsyncValue(:final error?) when !state.isLoading => _Message(
              text: switch (error) {
                UnknownFilterRuleException() => l10n.savedViewUnknownRule,
                ViewGoneException() => l10n.savedViewGone,
                NoConnectionException() ||
                RequestTimeoutException() => l10n.documentsErrorConnection,
                _ => l10n.documentsErrorOther,
              },
              onRetry: () => ref.invalidate(documentsNotifierProvider(_query)),
            ),
            _ => Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(semanticsLabel: l10n.loading),
              ),
            ),
          },
        ],
      ),
    );
  }

  Widget _documents(BuildContext context, WidgetRef ref, DocumentsList list) {
    final l10n = AppLocalizations.of(context);
    final documents = list.documents
        .take(max(1, view.pageSize ?? _defaultPageSize))
        .toList();
    if (documents.isEmpty) return _Message(text: l10n.noDocuments);

    final names = DocumentNames(
      correspondents:
          ref.watch(correspondentNamesProvider(_query)).value ?? const {},
      tags: ref.watch(documentTagsProvider(_query)).value ?? const {},
    );
    final fieldNames = ref.watch(fieldNamesNotifierProvider(accountId));
    final fields =
        FieldTexts.of(
          context,
          names: fieldNames,
          correspondents: names.correspondents,
        ).forBrowser(
          displayFields(
            view.displayFields,
            defaults: dashboardDefaultFields,
            user: user,
            customFieldIds: fieldNames.customFields.keys.toSet(),
          ),
        );
    final address = DocumentsAddress(_query, from: OpenedFrom.dashboard);
    void open(DocumentSummary document) =>
        context.go(address.document(document.id));
    void related(DocumentSummary document) => showRelatedSheet(
      context,
      accountId: accountId,
      document: document,
      names: names,
    );

    Widget item(DocumentSummary document, Widget child) => Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.relatedDocumentsAction): () =>
            related(document),
      },
      child: child,
    );

    return switch (view.dashboardView) {
      DocumentsView.list => Column(
        children: [
          for (final document in documents)
            item(
              document,
              _row(context, document, names, fields, open, related),
            ),
        ],
      ),
      DocumentsView.compact => Column(
        children: [
          for (final document in documents)
            item(
              document,
              DocumentCompactRow(
                accountId: accountId,
                document: document,
                subtitle: fields.details(document) ?? '',
                onTap: () => open(document),
                onLongPress: () => related(document),
              ),
            ),
        ],
      ),
      DocumentsView.thumbnails => Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (final document in documents)
              SizedBox(
                width: _cardWidth,
                height: DocumentCard.height(context),
                child: item(
                  document,
                  DocumentCard(
                    accountId: accountId,
                    document: document,
                    subtitle: fields.details(document) ?? '',
                    onTap: () => open(document),
                    onLongPress: () => related(document),
                  ),
                ),
              ),
          ],
        ),
      ),
    };
  }

  Widget _row(
    BuildContext context,
    DocumentSummary document,
    DocumentNames names,
    ViewFields fields,
    void Function(DocumentSummary document) open,
    void Function(DocumentSummary document) related,
  ) {
    final metrics = DocumentRowMetrics.of(context);
    final subtitle = fields.details(document);
    final hasTags = fields.showTags && names.hasTags(document);
    return SizedBox(
      height: metrics.height(
        hasCorrespondent: subtitle != null,
        hasTags: hasTags,
      ),
      child: DocumentRow(
        document: document,
        subtitle: subtitle,
        tags: hasTags ? names.tagsOf(document) : null,
        showDate: false,
        metrics: metrics,
        onTap: () => open(document),
        onLongPress: () => related(document),
      ),
    );
  }
}

/// Says something instead of the documents, with a retry if there is one.
class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (onRetry case final retry?) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: retry,
              child: Text(AppLocalizations.of(context).retry),
            ),
          ],
        ],
      ),
    );
  }
}
