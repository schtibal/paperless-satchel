import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/request_slots.dart';

void main() {
  late RequestSlots slots;
  late List<Completer<int>> running;

  setUp(() {
    slots = RequestSlots(2);
    running = [];
  });

  Future<int> action() {
    final result = Completer<int>();
    running.add(result);
    return result.future;
  }

  test('runs so many at a time, in order', () async {
    final results = [for (var i = 0; i < 4; i++) slots.run(action)];
    await pumpEventQueue();
    expect(running, hasLength(2));

    running[1].complete(1);
    await pumpEventQueue();
    expect(running, hasLength(3));

    running[0].complete(0);
    await pumpEventQueue();
    running[2].complete(2);
    running[3].complete(3);
    expect(await Future.wait(results), [0, 1, 2, 3]);
  });

  test('a failure makes room too', () async {
    final failing = [slots.run(action), slots.run(action)];
    final waiting = slots.run(action);
    await pumpEventQueue();
    for (final result in running.toList()) {
      result.completeError(StateError('failed'));
    }
    for (final result in failing) {
      await expectLater(result, throwsStateError);
    }
    await pumpEventQueue();
    running[2].complete(5);
    expect(await waiting, 5);
  });

  test('what is cancelled while it waits never runs', () async {
    final first = [slots.run(action), slots.run(action)];
    final cancel = Completer<void>();
    final cancelled = expectLater(
      slots.run(action, cancel: cancel.future),
      throwsA(isA<RequestCancelledException>()),
    );
    final last = slots.run(action);
    await pumpEventQueue();
    cancel.complete();
    await cancelled;

    running[0].complete(0);
    running[1].complete(1);
    await Future.wait(first);
    await pumpEventQueue();
    expect(running, hasLength(3));
    running[2].complete(9);
    expect(await last, 9);
  });

  test('what was cancelled before never runs', () async {
    await expectLater(
      slots.run(action, cancel: Future.value()),
      throwsA(isA<RequestCancelledException>()),
    );
    expect(running, isEmpty);
  });

  test('what was given a place and cancelled at once gives it back', () async {
    final first = [slots.run(action), slots.run(action)];
    final cancel = Completer<void>();
    final third = slots.run(action, cancel: cancel.future);
    unawaited(third.then<void>((_) {}, onError: (Object _) {}));
    await pumpEventQueue();
    running[0].complete(0);
    cancel.complete();
    await pumpEventQueue();
    if (running.length > 2) running[2].complete(2);
    await pumpEventQueue();

    final before = running.length;
    unawaited(slots.run(action));
    await pumpEventQueue();
    expect(running, hasLength(before + 1));
    running[1].complete(1);
    await Future.wait(first);
  });
}
