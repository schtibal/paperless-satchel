import 'dart:async';
import 'dart:collection';

import 'package:paperless_satchel/core/network/api_errors.dart';

/// Runs a limited number of actions at a time, in the order of asking.
class RequestSlots {
  RequestSlots(this.count);

  final int count;

  final _waiting = Queue<Completer<void>>();
  int _running = 0;

  /// Throws a [RequestCancelledException] when [cancel] completes before it is
  /// the turn of [action], which is then never run. It must not complete with
  /// an error.
  Future<T> run<T>(Future<T> Function() action, {Future<void>? cancel}) async {
    var cancelled = false;
    final turn = Completer<void>();
    unawaited(
      cancel?.then((_) {
        cancelled = true;
        if (!turn.isCompleted) {
          _waiting.remove(turn);
          turn.completeError(const RequestCancelledException());
        }
      }),
    );
    // Lets a cancel that is already complete be noticed.
    if (cancel != null) await Future<void>.value();
    if (cancelled) {
      turn.future.ignore();
      throw const RequestCancelledException();
    }

    if (_running < count) {
      _running++;
      turn.complete();
    } else {
      _waiting.add(turn);
    }
    await turn.future;
    try {
      if (cancelled) throw const RequestCancelledException();
      return await action();
    } finally {
      _next();
    }
  }

  /// Gives the place of a finished action to the next one.
  void _next() {
    if (_waiting.isEmpty) {
      _running--;
    } else {
      _waiting.removeFirst().complete();
    }
  }
}
