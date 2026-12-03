import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/features/accounts/presentation/account_menu.dart';
import 'package:paperless_satchel/features/home/presentation/menu_entry.dart';
import 'package:paperless_satchel/features/home/presentation/side_panel.dart';
import 'package:paperless_satchel/shared/window_layout.dart';

/// Opens the main menu over a narrow window. It closes before [onSelect].
Future<void> showMenuOverlay(
  BuildContext context, {
  required String accountId,
  required MenuEntry selected,
  required void Function(MenuEntry entry) onSelect,
  required void Function(int viewId) onSelectView,
  int? selectedView,
}) {
  // On the root navigator. The router closes what is there when the account
  // changes, and back gets there first.
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 250),
    // The menu slides by itself.
    transitionBuilder: (_, _, _, child) => child,
    pageBuilder: (_, animation, _) => _MenuOverlay(
      animation: animation,
      accountId: accountId,
      selected: selected,
      selectedView: selectedView,
      onSelect: onSelect,
      onSelectView: onSelectView,
    ),
  );
}

class _MenuOverlay extends StatelessWidget {
  const _MenuOverlay({
    required this.animation,
    required this.accountId,
    required this.selected,
    required this.selectedView,
    required this.onSelect,
    required this.onSelectView,
  });

  final Animation<double> animation;
  final String accountId;
  final MenuEntry selected;
  final int? selectedView;
  final void Function(MenuEntry entry) onSelect;
  final void Function(int viewId) onSelectView;

  @override
  Widget build(BuildContext context) {
    if (isWide(context)) {
      _remove(context);
      return const SizedBox.shrink();
    }
    final navigator = Navigator.of(context);

    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: SlideTransition(
        position: animation.drive(
          Tween(
            begin: const Offset(-1, 0),
            end: Offset.zero,
          ).chain(CurveTween(curve: Curves.easeInOut)),
        ),
        textDirection: Directionality.of(context),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: MaterialLocalizations.of(context).drawerLabel,
          child: SidePanel(
            accountId: accountId,
            selected: selected,
            selectedView: selectedView,
            onSelect: (entry) {
              navigator.pop();
              onSelect(entry);
            },
            onSelectView: (viewId) {
              navigator.pop();
              onSelectView(viewId);
            },
            onHide: navigator.pop,
            // The menu would be in the way once the list closes. The list
            // opens from the navigator, as this context goes with the menu.
            onAccounts: () {
              navigator.pop();
              showAccountList(navigator.context);
            },
          ),
        ),
      ),
    );
  }

  /// Without the animation of a pop, which would be seen in a wide window.
  void _remove(BuildContext context) {
    final route = ModalRoute.of(context)!;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    });
  }
}
