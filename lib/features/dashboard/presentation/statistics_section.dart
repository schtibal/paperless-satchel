import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/dashboard/domain/statistics.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_address.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Short names of common file types, by MIME type.
const _fileTypes = {
  'application/pdf': 'PDF',
  'image/jpeg': 'JPEG',
  'image/png': 'PNG',
  'image/tiff': 'TIFF',
  'image/gif': 'GIF',
  'image/webp': 'WEBP',
  'image/heic': 'HEIC',
  'text/plain': 'TXT',
  'text/csv': 'CSV',
  'message/rfc822': 'EML',
  'application/msword': 'DOC',
  'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
      'DOCX',
  'application/vnd.ms-excel': 'XLS',
  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'XLSX',
  'application/vnd.oasis.opendocument.text': 'ODT',
};

/// The short name of a file type, or the part after the slash.
String fileTypeName(String mimeType) =>
    _fileTypes[mimeType] ?? mimeType.split('/').last.toUpperCase();

/// The numbers of the server, on the dashboard.
class StatisticsSection extends StatelessWidget {
  const StatisticsSection({
    required this.accountId,
    required this.statistics,
    super.key,
  });

  final String accountId;
  final Statistics statistics;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final locale = Localizations.localeOf(context).toString();
    final numbers = NumberFormat.decimalPattern(locale);
    final inboxTag = statistics.inboxTags.length == 1
        ? statistics.inboxTags.single
        : null;

    Widget tile(String name, String value, {VoidCallback? onTap}) => Semantics(
      container: true,
      label: l10n.statisticsValue(name, value),
      excludeSemantics: true,
      button: onTap != null,
      onTap: onTap,
      child: ListTile(
        title: Text(name),
        trailing: Text(value, style: theme.textTheme.titleMedium),
        onTap: onTap,
      ),
    );

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Semantics(
              header: true,
              child: Text(
                l10n.statisticsTitle,
                style: theme.textTheme.titleMedium,
              ),
            ),
          ),
          if (statistics.documentsInbox case final inbox?)
            tile(
              l10n.statisticsInbox,
              numbers.format(inbox),
              onTap: inboxTag == null
                  ? null
                  : () => unawaited(
                      context.push(
                        DocumentsAddress(
                          DocumentsQuery(accountId, tagId: inboxTag),
                        ).path,
                      ),
                    ),
            ),
          tile(
            l10n.statisticsTotal,
            numbers.format(statistics.documentsTotal),
            onTap: () => context.go(AppPaths.home(accountId)),
          ),
          tile(
            l10n.statisticsCharacters,
            numbers.format(statistics.characterCount),
          ),
          if (statistics.currentAsn case final asn?)
            // A number that names a document, as in the web app.
            tile(l10n.statisticsAsn, '$asn'),
          if (statistics.fileTypes.length > 1 && statistics.documentsTotal > 0)
            _FileTypes(statistics: statistics),
        ],
      ),
    );
  }
}

/// The share of each file type, as a bar and as text.
class _FileTypes extends StatelessWidget {
  const _FileTypes({required this.statistics});

  final Statistics statistics;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final percent = NumberFormat.percentPattern(
      Localizations.localeOf(context).toString(),
    );
    final types = statistics.fileTypes;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.statisticsFileTypes, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                height: 12,
                child: Row(
                  spacing: 1,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (index, type) in types.indexed)
                      if (type.count > 0)
                        Expanded(
                          flex: type.count,
                          child: ColoredBox(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 1 - index / types.length,
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: [
              for (final type in types)
                Text(
                  l10n.statisticsFileType(
                    fileTypeName(type.mimeType),
                    percent.format(type.count / statistics.documentsTotal),
                  ),
                  style: theme.textTheme.bodySmall,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
