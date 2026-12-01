import 'dart:async';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/app_privacy.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_gate.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_page.dart';
import 'package:paperless_satchel/features/startup/presentation/loading_page.dart';

import '../../../support/fake_lock.dart';
import '../../../support/fake_method_channel.dart';
import '../../../support/pump_app.dart';

const _on = AppLockState(period: LockPeriod.onActivate);
const _locked = AppLockState(period: LockPeriod.onActivate, locked: true);

void main() {
  late FakeLock lock;

  // Nothing answers in a widget test otherwise.
  setUp(
    () => FakeMethodChannel(AppPrivacy.channel.name)
      ..answer('sharesScreen', (_) => false)
      ..install(),
  );

  Future<void> pump(
    WidgetTester tester,
    AppLockState state, {
    bool unlocks = true,
  }) async {
    lock = FakeLock(state);
    if (!unlocks) lock.result = .failed;
    await tester.pumpApp(
      LockGate(
        child: Scaffold(
          body: Column(
            children: [
              const TextField(),
              TextButton(onPressed: () {}, child: const Text('content')),
            ],
          ),
        ),
      ),
      overrides: [lockNotifierProvider.overrideWith(() => lock)],
      settle: false,
    );
    await tester.pump();
  }

  Finder content({bool skipOffstage = true}) =>
      find.text('content', skipOffstage: skipOffstage);

  Future<void> become(WidgetTester tester, AppLifecycleState state) async {
    tester.binding.handleAppLifecycleStateChanged(state);
    await tester.pump();
  }

  testWidgets('shows the app while it is not locked', (tester) async {
    await pump(tester, _on);
    expect(content(), findsOneWidget);
    expect(find.byType(LockPage), findsNothing);
  });

  testWidgets('shows that it is loading at first', (tester) async {
    await pump(tester, AppLockState.loading);
    expect(content(), findsNothing);
    expect(find.byType(LoadingPage), findsOneWidget);
  });

  testWidgets('shows nothing while it is covered', (tester) async {
    await pump(tester, _on.copyWith(covered: true));
    expect(content(), findsNothing);
    expect(find.byType(LockPage), findsNothing);
    lock.become(_on);
    await tester.pump();
    expect(content(), findsOneWidget);
  });

  testWidgets('nothing can be seen, read out or focused while locked', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pump(tester, _locked, unlocks: false);
    expect(find.byType(LockPage), findsOneWidget);
    expect(content(), findsNothing);
    expect(find.bySemanticsLabel('content'), findsNothing);
    final field = tester.state<EditableTextState>(
      find.byType(EditableText, skipOffstage: false),
    );
    field.widget.focusNode.requestFocus();
    await tester.pump();
    expect(field.widget.focusNode.hasFocus, isFalse);
    semantics.dispose();
  });

  testWidgets('locking takes the focus, and the content is kept', (
    tester,
  ) async {
    await pump(tester, _on);
    await tester.enterText(find.byType(TextField), 'typed');
    final focus = tester
        .state<EditableTextState>(find.byType(EditableText))
        .widget
        .focusNode;
    expect(focus.hasFocus, isTrue);
    lock.result = .failed;
    lock.become(_locked);
    await tester.pump();
    await tester.pump();
    expect(focus.hasFocus, isFalse);
    lock.become(_on);
    await tester.pump();
    expect(find.text('typed'), findsOneWidget);
  });

  testWidgets('a dialog is covered too', (tester) async {
    lock = FakeLock(_on);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpApp(
      LockGate(
        child: Navigator(
          key: navigator,
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      ),
      overrides: [lockNotifierProvider.overrideWith(() => lock)],
    );
    navigator.currentState!
        .push(
          DialogRoute<void>(
            context: navigator.currentContext!,
            builder: (_) => const AlertDialog(content: Text('dialog')),
          ),
        )
        .ignore();
    await tester.pumpAndSettle();
    expect(find.text('dialog'), findsOneWidget);
    lock.result = .failed;
    lock.become(_locked);
    await tester.pump();
    expect(find.text('dialog'), findsNothing);
  });

  testWidgets('passes on when the app is hidden and shown', (tester) async {
    await pump(tester, _on);
    await become(tester, AppLifecycleState.inactive);
    await become(tester, AppLifecycleState.hidden);
    await become(tester, AppLifecycleState.paused);
    expect(lock.calls, ['cover', 'hide']);
    await become(tester, AppLifecycleState.hidden);
    await become(tester, AppLifecycleState.inactive);
    await become(tester, AppLifecycleState.resumed);
    expect(lock.calls.last, 'show');
  });

  testWidgets(
    'covers when it becomes inactive',
    (tester) async {
      await pump(tester, _on);
      await become(tester, AppLifecycleState.inactive);
      expect(lock.calls, ['cover']);
      await become(tester, AppLifecycleState.resumed);
      expect(lock.calls, ['cover', 'show']);
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('does not cover a desktop window without the focus', (
    tester,
  ) async {
    await pump(tester, _on);
    await become(tester, AppLifecycleState.inactive);
    expect(lock.calls, isEmpty);
    await become(tester, AppLifecycleState.resumed);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('does not cover the app beside another one', (tester) async {
    FakeMethodChannel(AppPrivacy.channel.name)
      ..answer('sharesScreen', (_) => true)
      ..install();
    await pump(tester, _on);
    await become(tester, AppLifecycleState.inactive);
    expect(lock.calls, isEmpty);
    await become(tester, AppLifecycleState.resumed);
  });

  testWidgets('does not cover when the answer comes too late', (tester) async {
    final answer = Completer<bool>();
    FakeMethodChannel(AppPrivacy.channel.name)
      ..answer('sharesScreen', (_) => answer.future)
      ..install();
    await pump(tester, _on);
    await become(tester, AppLifecycleState.inactive);
    await become(tester, AppLifecycleState.resumed);
    answer.complete(false);
    await tester.pump();
    expect(lock.calls, ['show']);
  });

  group('back', () {
    final left = <String>[];
    final handlesBack = <bool>[];

    /// What leaving the app throws, if anything.
    PlatformException? error;

    void install(WidgetTester tester) {
      left.clear();
      handlesBack.clear();
      error = null;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
          handlesBack.add(call.arguments as bool);
        }
        if (call.method != 'SystemNavigator.pop') return null;
        left.add(call.method);
        if (error case final error?) throw error;
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
    }

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pump();
    }

    Future<void> checkBack(WidgetTester tester, {required bool fails}) async {
      install(tester);
      if (fails) error = PlatformException(code: 'x');
      final navigator = GlobalKey<NavigatorState>();
      lock = FakeLock(_on);
      await tester.pumpApp(
        LockGate(
          child: Navigator(
            key: navigator,
            onGenerateRoute: (_) =>
                MaterialPageRoute<void>(builder: (_) => const Text('first')),
          ),
        ),
        overrides: [lockNotifierProvider.overrideWith(() => lock)],
      );
      navigator.currentState!
          .push(MaterialPageRoute<void>(builder: (_) => const Text('second')))
          .ignore();
      await tester.pumpAndSettle();
      lock.result = .failed;
      lock.become(_locked);
      await tester.pump();
      await back(tester);
      expect(left, hasLength(1));
      lock.become(_on);
      await tester.pumpAndSettle();
      expect(find.text('second'), findsOneWidget);
    }

    for (final fails in [false, true]) {
      testWidgets('leaves the locked app only, leaving fails: $fails', (
        tester,
      ) async {
        await checkBack(tester, fails: fails);
      });
    }

    // Flutter would give the gesture of Android to the page below.
    testWidgets('gestures are left to Android while it is locked', (
      tester,
    ) async {
      install(tester);
      final pages = GlobalKey();
      void canPop(bool value) =>
          NavigationNotification(canHandlePop: value)
              .dispatch(pages.currentContext);
      lock = FakeLock(_on);
      await tester.pumpApp(
        LockGate(child: SizedBox(key: pages)),
        overrides: [lockNotifierProvider.overrideWith(() => lock)],
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      lock.calls.clear();
      canPop(true);
      await tester.pump();
      expect(handlesBack.last, isTrue);

      lock.result = .failed;
      lock.become(_locked);
      await tester.pump();
      await tester.pump();
      expect(handlesBack.last, isFalse);
      // The pages below can still change.
      canPop(true);
      await tester.pump();
      expect(handlesBack.last, isFalse);

      lock.become(_on);
      await tester.pump();
      await tester.pump();
      expect(handlesBack.last, isTrue);
    });

    testWidgets('is left to the app while it is not locked', (tester) async {
      await pump(tester, _on);
      final handled = await tester.binding.handlePopRoute();
      expect(handled, isFalse);
    });
  });
}
