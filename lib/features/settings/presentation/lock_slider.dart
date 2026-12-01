import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations.dart';

/// Says when the app asks to be unlocked. Fixed while the lock is off.
class LockSlider extends ConsumerStatefulWidget {
  const LockSlider({super.key});

  @override
  ConsumerState<LockSlider> createState() => _LockSliderState();
}

class _LockSliderState extends ConsumerState<LockSlider> {
  /// Where the user has moved the slider, until that is saved.
  LockPeriod? _moved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(lockNotifierProvider);
    final period = _moved ?? state.period;
    final last = LockPeriod.values.length - 1;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.lockWhen, style: Theme.of(context).textTheme.bodyLarge),
          Text(_name(l10n, period)),
          Slider(
            padding: const EdgeInsets.symmetric(vertical: 16),
            max: last.toDouble(),
            divisions: last,
            value: period.index.toDouble(),
            semanticFormatterCallback: (value) =>
                _name(l10n, LockPeriod.values[value.round()]),
            onChanged: state.isOn
                ? (value) =>
                      setState(() => _moved = LockPeriod.values[value.round()])
                : null,
            onChangeEnd: (value) => _save(LockPeriod.values[value.round()]),
          ),
        ],
      ),
    );
  }

  Future<void> _save(LockPeriod period) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(lockNotifierProvider.notifier).setPeriod(period);
    } on Exception {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.settingNotSaved)));
    }
    if (mounted) setState(() => _moved = null);
  }

  String _name(AppLocalizations l10n, LockPeriod period) => switch (period) {
    LockPeriod.onActivate => l10n.lockOnActivate,
    LockPeriod.onStartup => l10n.lockOnStartup,
    LockPeriod.minutes5 => l10n.lockAfterMinutes(5),
    LockPeriod.minutes30 => l10n.lockAfterMinutes(30),
    LockPeriod.hours4 => l10n.lockAfterHours(4),
    LockPeriod.hours12 => l10n.lockAfterHours(12),
    LockPeriod.day1 => l10n.lockAfterDays(1),
    LockPeriod.days3 => l10n.lockAfterDays(3),
    LockPeriod.week1 => l10n.lockAfterWeeks(1),
    LockPeriod.never => l10n.lockNever,
  };
}
