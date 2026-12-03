import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/home/presentation/menu_choice.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/shared/on_resume.dart';

/// Asks the server for the documents of [query] again, quietly, when the app
/// comes back from the background (after the lock, if it locks), and when
/// they are chosen in the menu while they are shown: Documents for all, a saved
/// view for its own. Ctrl+R and F5 refresh too.
class DocumentsRefresher extends ConsumerWidget {
  const DocumentsRefresher({
    required this.query,
    required this.child,
    super.key,
  });

  final DocumentsQuery query;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void refresh({bool quiet = true}) => unawaited(
      ref.read(documentsNotifierProvider(query).notifier).refresh(quiet: quiet),
    );

    ref.listen(menuChoiceProvider, (_, choice) {
      // Another list is opened, which asks the server by itself.
      final shown = switch (choice) {
        (entry: MenuEntry.documents, view: _, number: _) => !query.isFiltered,
        (entry: MenuEntry.savedViews, :final view?, number: _) =>
          view == query.viewId,
        _ => false,
      };
      if (shown) refresh();
    });

    return OnResume(
      onResume: refresh,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.f5): () =>
              refresh(quiet: false),
          const SingleActivator(LogicalKeyboardKey.keyR, control: true): () =>
              refresh(quiet: false),
        },
        // Keys reach the shortcuts also when nothing else has the focus.
        child: Focus(autofocus: true, child: child),
      ),
    );
  }
}
