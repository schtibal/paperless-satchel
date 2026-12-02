import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

void main() {
  late List<Duration> delays;
  late List<_FakeTimer> timers;
  late int retries;
  late Reconnect reconnect;

  setUp(() {
    delays = [];
    timers = [];
    retries = 0;
    reconnect = Reconnect(
      () => retries++,
      startTimer: (delay, callback) {
        delays.add(delay);
        return timers.lastOrNull?.active ?? false
            ? throw StateError('Two timers at once')
            : (timers..add(_FakeTimer(callback))).last;
      },
    );
  });

  void fire() => timers.last.fire();

  test('tries again later, and longer after each failure', () {
    for (var i = 0; i < 7; i++) {
      reconnect.failed(const NoConnectionException());
      fire();
    }

    expect(retries, 7);
    expect(
      [for (final delay in delays) delay.inSeconds],
      [10, 20, 40, 80, 120, 120, 120],
    );
  });

  test('a time limit counts as no connection', () {
    reconnect.failed(const RequestTimeoutException());

    expect(delays, hasLength(1));
  });

  test('other failures are not tried again', () {
    reconnect
      ..failed(const ServerErrorException())
      ..failed(const NoPermissionException())
      ..failed(Exception('other'));

    expect(delays, isEmpty);
  });

  test('a success starts again at the shortest delay', () {
    reconnect.failed(const NoConnectionException());
    fire();
    reconnect
      ..failed(const NoConnectionException())
      ..succeeded();
    expect(timers.last.active, isFalse);

    reconnect.failed(const NoConnectionException());
    expect(delays.last, const Duration(seconds: 10));
  });

  test('a second failure before the retry plans only one', () {
    reconnect
      ..failed(const NoConnectionException())
      ..failed(const NoConnectionException());

    expect(timers.where((timer) => timer.active), hasLength(1));
  });

  test('cancelling stops the retry', () {
    reconnect
      ..failed(const NoConnectionException())
      ..cancel();

    expect(timers.single.active, isFalse);
  });

  test('says which failures are of the connection', () {
    expect(isConnectionError(const NoConnectionException()), isTrue);
    expect(isConnectionError(const RequestTimeoutException()), isTrue);
    expect(isConnectionError(const ServerErrorException()), isFalse);
  });
}

class _FakeTimer implements Timer {
  _FakeTimer(this._callback);

  final void Function() _callback;

  @override
  bool isActive = true;

  bool get active => isActive;

  void fire() {
    if (!isActive) return;
    isActive = false;
    _callback();
  }

  @override
  void cancel() => isActive = false;

  @override
  int get tick => 0;
}
