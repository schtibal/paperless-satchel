import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/routing/app_paths.dart';
import 'package:paperless_satchel/features/home/presentation/bottom_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// The main menu around a page of an account.
class HomePage extends ConsumerStatefulWidget {
  const HomePage({
    required this.accountId,
    required this.selected,
    required this.documentOpen,
    required this.child,
    super.key,
  });

  final String accountId;

  /// The menu entry that [child] belongs to.
  final MenuEntry selected;

  /// Whether [child] is a document, which has a narrow window for itself.
  final bool documentOpen;

  final Widget child;

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage>
    with SingleTickerProviderStateMixin {
  /// How much of the bottom menu is on the screen.
  late final _menu = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: widget.documentOpen ? 0 : 1,
  );

  @override
  void didUpdateWidget(HomePage old) {
    super.didUpdateWidget(old);
    if (old.documentOpen == widget.documentOpen) return;
    final target = widget.documentOpen ? 0.0 : 1.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _menu.value = target;
    } else {
      _menu.animateTo(target, curve: Curves.easeInOut);
    }
  }

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isWide(context)) {
      return Scaffold(
        body: SafeArea(
          top: false,
          bottom: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isMenuPanelShown(context, ref))
                SidePanel(selected: widget.selected, onSelect: _select),
              Expanded(child: widget.child),
            ],
          ),
        ),
      );
    }
    return ListenableBuilder(
      listenable: _menu,
      builder: (_, _) => Scaffold(
        bottomNavigationBar: _menu.value == 0
            ? null
            : ClipRect(
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: _menu.value,
                  child: BottomMenu(
                    selected: widget.selected,
                    onSelect: _select,
                  ),
                ),
              ),
        body: widget.child,
      ),
    );
  }

  void _select(MenuEntry entry) =>
      context.go(AppPaths.menuEntry(widget.accountId, entry.path));
}
