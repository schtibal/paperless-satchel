import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/lock_period.dart';

void main() {
  final hidden = DateTime.utc(2026, 12, 1, 12);

  bool mustLock(
    LockPeriod period, {
    bool starting = false,
    DateTime? hiddenAt,
    DateTime? now,
  }) => period.mustLock(
    starting: starting,
    hiddenAt: hiddenAt,
    now: now ?? hidden,
  );

  test('what is stored can be read', () {
    for (final period in LockPeriod.values) {
      expect(LockPeriod.parse(period.saved), period);
    }
  });

  test('nothing stored is never, anything unknown is the strictest', () {
    expect(LockPeriod.parse(null), LockPeriod.never);
    expect(LockPeriod.parse('of a newer app'), LockPeriod.onActivate);
  });

  test('on activate locks always', () {
    expect(mustLock(LockPeriod.onActivate, hiddenAt: hidden), isTrue);
    expect(mustLock(LockPeriod.onActivate, starting: true), isTrue);
  });

  test('on startup locks at a start only', () {
    expect(mustLock(LockPeriod.onStartup, hiddenAt: hidden), isFalse);
    expect(
      mustLock(LockPeriod.onStartup, starting: true, hiddenAt: hidden),
      isTrue,
    );
  });

  test('never does not lock', () {
    expect(mustLock(LockPeriod.never), isFalse);
    expect(mustLock(LockPeriod.never, starting: true), isFalse);
  });

  for (final period in LockPeriod.values.where((p) => p.duration != null)) {
    for (final starting in [true, false]) {
      test('${period.name} counts, starting: $starting', () {
        final end = hidden.add(period.duration!);
        bool at(DateTime now) =>
            mustLock(period, starting: starting, hiddenAt: hidden, now: now);
        expect(at(end.subtract(const Duration(seconds: 1))), isFalse);
        expect(at(end), isTrue);
        // The clock was changed.
        expect(at(hidden.subtract(const Duration(seconds: 1))), isTrue);
        // Not known when.
        expect(mustLock(period, starting: starting), isTrue);
      });
    }
  }
}
