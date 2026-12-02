import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/home/presentation/menu_choice.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/menu_overlay.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The main menu around a page of an account.
class HomePage extends ConsumerWidget {
  const HomePage({
    required this.accountId,
    required this.selected,
    required this.child,
    super.key,
  });

  final String accountId;

  /// The menu entry that [child] belongs to.
  final MenuEntry selected;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void select(MenuEntry entry) {
      ref.read(menuChoiceProvider.notifier).choose(entry);
      context.go(AppPaths.menuEntry(accountId, entry.path));
    }

    return Scaffold(
      body: SafeArea(
        top: false,
        bottom: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isMenuPanelShown(context, ref))
              SidePanel(
                selected: selected,
                onSelect: select,
                onHide: ref.read(menuPanelNotifierProvider.notifier).hide,
              ),
            Expanded(
              child: MenuOpener(
                open: () => unawaited(
                  showMenuOverlay(
                    context,
                    selected: selected,
                    onSelect: select,
                  ),
                ),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
