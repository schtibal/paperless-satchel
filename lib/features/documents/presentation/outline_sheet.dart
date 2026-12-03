import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/presentation/document_navigation.dart';
import 'package:paperless_satchel/features/documents/presentation/pdf_handle.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// How far each level is indented.
const _indent = 24.0;

/// Shows the [outline] of the document with its levels. Choosing an entry
/// goes there.
Future<void> showOutline(
  BuildContext context,
  List<PdfOutlineEntry> outline,
  DocumentNavigation navigation,
) async {
  final page = await showModalBottomSheet<int>(
    context: context,
    // The router closes what is there when the account changes.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 1,
      builder: (context, scroll) => ListView(
        controller: scroll,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Semantics(
              header: true,
              child: Text(
                AppLocalizations.of(context).documentOutline,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          for (final (entry, level) in _flatten(outline, 0))
            ListTile(
              contentPadding: EdgeInsetsDirectional.only(
                start: 24 + level * _indent,
                end: 24,
              ),
              title: Text(entry.title),
              trailing: switch (entry.page) {
                final page? => Text(
                  AppLocalizations.of(context).documentOutlinePage(page),
                ),
                null => null,
              },
              enabled: entry.page != null,
              onTap: () => Navigator.of(sheet).pop(entry.page),
            ),
        ],
      ),
    ),
  );
  if (page != null) navigation.jumpTo(page);
}

Iterable<(PdfOutlineEntry, int)> _flatten(
  List<PdfOutlineEntry> entries,
  int level,
) sync* {
  for (final entry in entries) {
    yield (entry, level);
    yield* _flatten(entry.children, level + 1);
  }
}
