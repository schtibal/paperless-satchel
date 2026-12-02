import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';

const _delays = [10, 20, 40, 80, 120];

/// Starts a timer, as [Timer.new].
typedef StartTimer = Timer Function(Duration delay, void Function() callback);

/// How the app waits to try again. Tests decide when it fires.
final startTimerProvider = Provider<StartTimer>((ref) => Timer.new);

/// Tries something again after it failed for lack of a connection: after 10,
/// 20, 40 and 80 seconds, and then every 2 minutes, until it succeeds or
/// [cancel] is called.
class Reconnect {
  Reconnect(this._retry, {this._startTimer = Timer.new});

  final void Function() _retry;
  final StartTimer _startTimer;
  Timer? _timer;
  int _failures = 0;

  /// After a failure. Plans to try again if [error] is one of the connection.
  void failed(Object error) {
    if (!isConnectionError(error)) return;
    _timer?.cancel();
    final seconds = _delays[_failures.clamp(0, _delays.length - 1)];
    _failures++;
    _timer = _startTimer(Duration(seconds: seconds), _retry);
  }

  /// After a success. Starts again at 10 seconds.
  void succeeded() {
    _failures = 0;
    cancel();
  }

  void cancel() {
    _timer?.cancel();
    _timer = null;
  }
}

/// Whether [error] means that the server could not be reached.
bool isConnectionError(Object error) =>
    error is NoConnectionException || error is RequestTimeoutException;
