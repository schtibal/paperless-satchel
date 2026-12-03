import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/lock_notifier.dart';

/// Calls [onResume] when the app comes back from the background, after the
/// lock if it locks.
class OnResume extends ConsumerStatefulWidget {
  const OnResume({required this.onResume, required this.child, super.key});

  final VoidCallback onResume;
  final Widget child;

  @override
  ConsumerState<OnResume> createState() => _OnResumeState();
}

class _OnResumeState extends ConsumerState<OnResume> {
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

  void _onResume() {
    // After the lock, which hears the same event, has decided.
    scheduleMicrotask(() {
      if (!mounted) return;
      if (ref.read(lockNotifierProvider).locked) {
        _afterUnlock = true;
      } else {
        widget.onResume();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(lockNotifierProvider.select((state) => state.locked), (
      _,
      locked,
    ) {
      if (locked || !_afterUnlock) return;
      _afterUnlock = false;
      widget.onResume();
    });
    return widget.child;
  }
}
