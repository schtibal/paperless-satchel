/// When the app asks to be unlocked.
enum LockPeriod {
  onActivate('on_activate'),
  onStartup('on_startup'),
  minutes5('5_minutes', Duration(minutes: 5)),
  minutes30('30_minutes', Duration(minutes: 30)),
  hours4('4_hours', Duration(hours: 4)),
  hours12('12_hours', Duration(hours: 12)),
  day1('1_day', Duration(days: 1)),
  days3('3_days', Duration(days: 3)),
  week1('1_week', Duration(days: 7)),
  never('never');

  const LockPeriod(this.saved, [this.duration]);

  /// How it is stored.
  final String saved;

  /// How long the app may be hidden. Null for the settings without a time.
  final Duration? duration;

  /// What was stored. Nothing stored means that the lock is off.
  static LockPeriod parse(String? saved) {
    if (saved == null) return never;
    for (final period in values) {
      if (period.saved == saved) return period;
    }
    // Of a newer app. The strictest is the safest.
    return onActivate;
  }

  /// Whether to lock the app at [now]. It was last hidden at [hiddenAt], if
  /// that is known.
  bool mustLock({
    required bool starting,
    required DateTime? hiddenAt,
    required DateTime now,
  }) {
    switch (this) {
      case onActivate:
        return true;
      case onStartup:
        return starting;
      case never:
        return false;
      default:
        if (hiddenAt == null) return true;
        final passed = now.difference(hiddenAt);
        return passed.isNegative || passed >= duration!;
    }
  }
}
