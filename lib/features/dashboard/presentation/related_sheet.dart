import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/document_names.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Lists the correspondent and tags of [document], each leading to the
/// documents with it.
void showRelatedSheet(
  BuildContext context, {
  required String accountId,
  required DocumentSummary document,
  required DocumentNames names,
}) {
  final l10n = AppLocalizations.of(context);
  final correspondent = names.correspondentOf(document);
  final tags = names.tagsOf(document) ?? const [];
  void show(DocumentsQuery query) =>
      unawaited(GoRouter.of(context).push(DocumentsAddress(query).path));

  unawaited(
    showModalBottomSheet<void>(
      context: context,
      // The router closes what is there when the account changes.
      useRootNavigator: true,
      showDragHandle: true,
      builder: (sheet) {
        void choose(DocumentsQuery query) {
          Navigator.of(sheet).pop();
          show(query);
        }

        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  l10n.relatedDocuments(document.title),
                  style: Theme.of(sheet).textTheme.titleMedium,
                ),
              ),
              if (document.correspondentId case final id?
                  when correspondent != null && correspondent.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(l10n.documentsOfCorrespondent(correspondent)),
                  onTap: () =>
                      choose(DocumentsQuery(accountId, correspondentId: id)),
                ),
              for (final tag in tags)
                ListTile(
                  leading: const Icon(Icons.sell_outlined),
                  title: Text(l10n.documentsWithTag(tag.name)),
                  onTap: () => choose(DocumentsQuery(accountId, tagId: tag.id)),
                ),
            ],
          ),
        );
      },
    ),
  );
}
