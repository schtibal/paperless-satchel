import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/auth_prompts.dart';

void main() {
  late AuthPrompts prompts;

  setUp(() => prompts = AuthPrompts());

  test('none is shown at first', () {
    expect(prompts.isShown, isFalse);
  });

  test('one is shown until it ends, and gives its result', () async {
    final end = Completer<int>();
    final result = prompts.show(() => end.future);
    expect(prompts.isShown, isTrue);
    end.complete(7);
    expect(await result, 7);
    expect(prompts.isShown, isFalse);
  });

  test('one that fails is not shown any more', () async {
    await expectLater(
      prompts.show(() async => throw const FormatException()),
      throwsFormatException,
    );
    expect(prompts.isShown, isFalse);
  });

  test('two are shown until both end', () async {
    final first = Completer<void>();
    final second = Completer<void>();
    final results = [
      prompts.show(() => first.future),
      prompts.show(() => second.future),
    ];
    first.complete();
    await results.first;
    expect(prompts.isShown, isTrue);
    second.complete();
    await results.last;
    expect(prompts.isShown, isFalse);
  });
}
