import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/home/presentation/menu_choice.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_overlay.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/shared/on_resume.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The main menu around a page of an account.
class HomePage extends ConsumerWidget {
  const HomePage({
    required this.accountId,
    required this.selected,
    required this.child,
    this.selectedView,
    super.key,
  });

  final String accountId;

  /// The menu entry that [child] belongs to.
  final MenuEntry selected;

  /// The saved view that [child] shows, if it shows one.
  final int? selectedView;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void select(MenuEntry entry) {
      ref.read(menuChoiceProvider.notifier).choose(entry);
      context.go(AppPaths.menuEntry(accountId, entry.path));
    }

    void selectView(int viewId) {
      ref
          .read(menuChoiceProvider.notifier)
          .choose(MenuEntry.savedViews, view: viewId);
      context.go(AppPaths.view(accountId, viewId));
    }

    // The menu shows them at once, also in a narrow window, where it is built
    // only when it is opened.
    ref.listen(savedViewsNotifierProvider(accountId), (_, _) {});

    return OnResume(
      onResume: () => unawaited(
        ref
            .read(savedViewsNotifierProvider(accountId).notifier)
            .refresh(quiet: true),
      ),
      child: Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isMenuPanelShown(context, ref))
                SidePanel(
                  accountId: accountId,
                  selected: selected,
                  selectedView: selectedView,
                  onSelect: select,
                  onSelectView: selectView,
                  onHide: ref.read(menuPanelNotifierProvider.notifier).hide,
                ),
              Expanded(
                child: MenuOpener(
                  open: () => unawaited(
                    showMenuOverlay(
                      context,
                      accountId: accountId,
                      selected: selected,
                      selectedView: selectedView,
                      onSelect: select,
                      onSelectView: selectView,
                    ),
                  ),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
