import 'dart:async';

import 'package:paperless_satchel/shared/reconnect.dart';

/// A timer that fires when the test says.
class PlannedTimer implements Timer {
  PlannedTimer(this.delay, this._callback);

  final Duration delay;
  final void Function() _callback;

  @override
  bool isActive = true;

  void fire() {
    isActive = false;
    _callback();
  }

  @override
  void cancel() => isActive = false;

  @override
  int get tick => 0;
}

/// Starts timers that are added to [planned] instead of firing.
StartTimer planTimer(List<PlannedTimer> planned) => (delay, callback) {
  final timer = PlannedTimer(delay, callback);
  planned.add(timer);
  return timer;
};
