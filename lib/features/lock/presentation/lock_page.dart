import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_texts.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Covers the locked app, and offers to unlock it.
class LockPage extends ConsumerStatefulWidget {
  const LockPage({super.key});

  @override
  ConsumerState<LockPage> createState() => _LockPageState();
}

class _LockPageState extends ConsumerState<LockPage> {
  bool _prompting = false;
  AuthResult? _result;

  @override
  void initState() {
    super.initState();
    // Once by itself. After that, the user decides.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_unlock());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final message = switch (_result) {
      null || AuthResult.success => null,
      AuthResult.failed => l10n.unlockFailed,
      AuthResult.unavailable => l10n.lockUnavailable,
    };

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              spacing: 24,
              children: [
                const Icon(Icons.lock_outline, size: 48),
                Text(
                  l10n.lockTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                if (message != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(message, textAlign: TextAlign.center),
                  ),
                FilledButton(
                  onPressed: _prompting ? null : _unlock,
                  child: Text(l10n.unlock),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _unlock() async {
    final texts = authTexts(AppLocalizations.of(context));
    setState(() => _prompting = true);
    final result = await ref.read(lockNotifierProvider.notifier).unlock(texts);
    if (!mounted) return;
    setState(() {
      _prompting = false;
      _result = result;
    });
  }
}
