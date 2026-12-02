import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/features/home/presentation/menu_choice.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';

/// Asks the server for the documents of [query] again, quietly, when the app
/// comes back from the background (after the lock, if it locks), and when
/// Documents is chosen in the menu while they are shown. Ctrl+R and F5 refresh
/// too.
class DocumentsRefresher extends ConsumerStatefulWidget {
  const DocumentsRefresher({
    required this.query,
    required this.child,
    super.key,
  });

  final DocumentsQuery query;
  final Widget child;

  @override
  ConsumerState<DocumentsRefresher> createState() => _DocumentsRefresherState();
}

class _DocumentsRefresherState extends ConsumerState<DocumentsRefresher> {
  late final AppLifecycleListener _lifecycle;

  /// Whether the app came back while locked.
  bool _afterUnlock = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _onResume);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  DocumentsNotifier get _notifier =>
      ref.read(documentsNotifierProvider(widget.query).notifier);

  void _refresh({bool quiet = true}) =>
      unawaited(_notifier.refresh(quiet: quiet));

  void _onResume() {
    // After the lock, which hears the same event, has decided.
    scheduleMicrotask(() {
      if (!mounted) return;
      if (ref.read(lockNotifierProvider).locked) {
        _afterUnlock = true;
      } else {
        _refresh();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..listen(lockNotifierProvider.select((state) => state.locked), (
        _,
        locked,
      ) {
        if (locked || !_afterUnlock) return;
        _afterUnlock = false;
        _refresh();
      })
      ..listen(menuChoiceProvider, (_, choice) {
        // Another list is opened, which asks the server by itself.
        if (choice?.entry == MenuEntry.documents && !widget.query.isFiltered) {
          _refresh();
        }
      });

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f5): () =>
            _refresh(quiet: false),
        const SingleActivator(LogicalKeyboardKey.keyR, control: true): () =>
            _refresh(quiet: false),
      },
      // Keys reach the shortcuts also when nothing else has the focus.
      child: Focus(autofocus: true, child: widget.child),
    );
  }
}
