import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/app_privacy.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_page.dart';
import 'package:paperless_satchel/features/startup/presentation/loading_page.dart';

/// Shows [child] only while the app is not locked. It keeps its state meanwhile.
class LockGate extends ConsumerStatefulWidget {
  const LockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<LockGate> createState() => _LockGateState();
}

class _LockGateState extends ConsumerState<LockGate>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    // Before the router does, so that Back is asked for here first.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(lockNotifierProvider.notifier);
    switch (state) {
      case AppLifecycleState.inactive:
        unawaited(_coverInactive());
      case AppLifecycleState.hidden:
        unawaited(lock.hide());
      case AppLifecycleState.resumed:
        lock.show();
      case AppLifecycleState.paused || AppLifecycleState.detached:
        break;
    }
  }

  /// Both app switchers can show the app as it is now. iOS draws nothing new
  /// once the app is hidden.
  Future<void> _coverInactive() async {
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
        ref.read(lockNotifierProvider.notifier).cover();
      case TargetPlatform.android:
        final shares = await ref.read(appPrivacyProvider).sharesScreen();
        final state = WidgetsBinding.instance.lifecycleState;
        if (!mounted || shares || state == AppLifecycleState.resumed) return;
        ref.read(lockNotifierProvider.notifier).cover();
      default:
        break;
    }
  }

  /// Whether the pages handle Back, as they last said.
  bool _pagesHandleBack = false;

  bool _onNavigation(NavigationNotification notification) {
    _pagesHandleBack = notification.canHandlePop;
    // Keeps it from Android while locked. See below.
    return ref.read(lockNotifierProvider).locked;
  }

  /// While locked, Android handles Back. Flutter would give its gesture to the
  /// page below.
  void _onLocked(bool locked) =>
      SystemNavigator.setFrameworkHandlesBack(!locked && _pagesHandleBack)
          .ignore();

  @override
  Future<bool> didPopRoute() async {
    final state = ref.read(lockNotifierProvider);
    if (!state.locked && !state.covered) return false;
    // Whatever comes of it, the router must not get it instead.
    SystemNavigator.pop().ignore();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(lockNotifierProvider);
    ref.listen(
      lockNotifierProvider.select((state) => state.locked),
      (_, locked) => _onLocked(locked),
    );
    final hidden = !state.loaded || state.locked || state.covered;

    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: hidden,
          child: ExcludeFocus(
            excluding: hidden,
            child: TickerMode(
              enabled: !hidden,
              child: NotificationListener<NavigationNotification>(
                onNotification: _onNavigation,
                child: widget.child,
              ),
            ),
          ),
        ),
        if (!state.loaded)
          const LoadingPage()
        else if (state.locked)
          const LockPage()
        else if (state.covered)
          ColoredBox(color: Theme.of(context).colorScheme.surface),
      ],
    );
  }
}
