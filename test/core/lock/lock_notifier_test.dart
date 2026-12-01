import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/lock/app_privacy.dart';
import 'package:paperless_satchel/core/lock/auth_prompts.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/app_directories.dart';

import '../../support/fake_app_directories.dart';
import '../../support/fake_device_auth.dart';
import '../../support/fake_secret_store.dart';

class _FakePrivacy implements AppPrivacy {
  final calls = <bool>[];

  @override
  Future<bool> sharesScreen() async => false;

  @override
  Future<void> hideContent(bool hide) async => calls.add(hide);
}

void main() {
  late FakeSecretStore secrets;
  late AppDirectories directories;
  late FakeDeviceAuth auth;
  late _FakePrivacy privacy;
  late DateTime now;
  late ProviderContainer container;

  ProviderContainer create() => ProviderContainer(
    retry: noRetry,
    overrides: [
      secretStoreProvider.overrideWithValue(secrets),
      appDirectoriesProvider.overrideWith((ref) async => directories),
      deviceAuthProvider.overrideWithValue(auth),
      appPrivacyProvider.overrideWithValue(privacy),
      clockProvider.overrideWithValue(() => now),
    ],
  );

  AppLockState state() => container.read(lockNotifierProvider);
  LockNotifier lock() => container.read(lockNotifierProvider.notifier);

  Future<void> wait() async {
    for (var i = 0; i < 300 && !state().loaded; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Future<void> load() async {
    container = create();
    container.listen(lockNotifierProvider, (_, _) {});
    await wait();
  }

  Future<void> stop() async {
    if (container.read(accountStoreProvider).value case final store?) {
      await store.close();
    }
    container.dispose();
  }

  Future<void> restart() async {
    await stop();
    await load();
  }

  Future<void> turnOn([LockPeriod period = LockPeriod.onStartup]) async {
    expect(await lock().turnOn(fakeAuthTexts), AuthResult.success);
    await lock().setPeriod(period);
  }

  void pass(Duration time) => now = now.add(time);

  setUp(() async {
    secrets = FakeSecretStore();
    directories = fakeAppDirectories();
    auth = FakeDeviceAuth();
    privacy = _FakePrivacy();
    now = DateTime.utc(2026, 12, 1, 12);
    addTearDown(stop);
    await load();
  });

  test('is off at first', () {
    expect(state(), const AppLockState());
    expect(privacy.calls, isNot(contains(true)));
  });

  test('nothing may be shown while it loads', () async {
    await stop();
    container = create();
    container.listen(lockNotifierProvider, (_, _) {});
    expect(state().loaded, isFalse);
    await wait();
    expect(state().loaded, isTrue);
  });

  test('is open when storage fails, which shows an error itself', () async {
    await stop();
    secrets.failWhen = (_) => true;
    await load();
    expect(state(), const AppLockState());
  });

  group('turning on', () {
    test('prompts, starts with on startup, and is kept', () async {
      expect(await lock().turnOn(fakeAuthTexts), AuthResult.success);
      expect(auth.prompts, [fakeAuthTexts]);
      expect(state().period, LockPeriod.onStartup);
      expect(state().locked, isFalse);
      expect(privacy.calls.last, isTrue);
      await restart();
      expect(state().period, LockPeriod.onStartup);
      expect(state().locked, isTrue);
      expect(privacy.calls.last, isTrue);
    });

    for (final result in [AuthResult.failed, AuthResult.unavailable]) {
      test('stays off: ${result.name}', () async {
        auth.result = result;
        expect(await lock().turnOn(fakeAuthTexts), result);
        expect(state().isOn, isFalse);
        await restart();
        expect(state(), const AppLockState());
      });
    }
  });

  test('turning off is kept and does not prompt', () async {
    await turnOn();
    await lock().setPeriod(LockPeriod.never);
    expect(state().isOn, isFalse);
    expect(auth.prompts, hasLength(1));
    expect(privacy.calls.last, isFalse);
    await restart();
    expect(state(), const AppLockState());
  });

  test('the period survives removing the accounts', () async {
    await turnOn(LockPeriod.hours4);
    final accounts = container.read(accountsNotifierProvider.notifier);
    final account = await accounts.add(
      serverUrl: Uri.parse('https://docs.example.com'),
      username: 'user',
      token: 'token',
    );
    await accounts.logOut(account.id);
    await accounts.remove(account.id);
    await restart();
    expect(state().period, LockPeriod.hours4);
  });

  group('unlocking', () {
    setUp(() async {
      await turnOn();
      await restart();
    });

    test('opens the app', () async {
      expect(state().locked, isTrue);
      expect(await lock().unlock(fakeAuthTexts), AuthResult.success);
      expect(state().locked, isFalse);
    });

    for (final result in [AuthResult.failed, AuthResult.unavailable]) {
      test('stays locked: ${result.name}', () async {
        auth.result = result;
        expect(await lock().unlock(fakeAuthTexts), result);
        expect(state().locked, isTrue);
        expect(state().isOn, isTrue);
      });
    }

    test('prompts once at a time', () async {
      AuthResult? second;
      auth.during = () async => second = await lock().unlock(fakeAuthTexts);
      expect(await lock().unlock(fakeAuthTexts), AuthResult.success);
      expect(second, AuthResult.failed);
      // The first was for turning it on.
      expect(auth.prompts, hasLength(2));
    });
  });

  group('coming back', () {
    Future<void> away(Duration time) async {
      await lock().hide();
      pass(time);
      lock().show();
    }

    test('off does nothing', () async {
      await away(const Duration(days: 30));
      expect(state(), const AppLockState());
    });

    test('on activate locks at once', () async {
      await turnOn(LockPeriod.onActivate);
      await away(Duration.zero);
      expect(state().locked, isTrue);
    });

    test('on startup does not lock', () async {
      await turnOn();
      await away(const Duration(days: 30));
      expect(state().locked, isFalse);
    });

    test('a time locks when it has passed', () async {
      await turnOn(LockPeriod.minutes5);
      await away(const Duration(minutes: 4));
      expect(state().locked, isFalse);
      await away(const Duration(minutes: 5));
      expect(state().locked, isTrue);
    });

    test('the time counts from when it was first hidden', () async {
      await turnOn(LockPeriod.minutes5);
      await lock().hide();
      pass(const Duration(minutes: 5));
      // Android says it again on the way back.
      await lock().hide();
      lock().show();
      expect(state().locked, isTrue);
    });

    test('is covered in between', () async {
      await turnOn();
      await lock().hide();
      expect(state().covered, isTrue);
      lock().show();
      expect(state().covered, isFalse);
      lock().cover();
      expect(state().covered, isTrue);
      lock().show();
      expect(state().covered, isFalse);
      expect(state().locked, isFalse);
    });

    test('is not covered while the lock is off', () async {
      await lock().hide();
      lock().cover();
      expect(state().covered, isFalse);
    });

    test('a prompt for a key that hides the app does not lock it', () async {
      await turnOn(LockPeriod.onActivate);
      await container.read(authPromptsProvider).show(() async {
        await lock().hide();
        lock().show();
      });
      expect(state().locked, isFalse);
      expect(state().covered, isFalse);
    });

    test('a prompt that hides the app does not lock it again', () async {
      await turnOn(LockPeriod.onActivate);
      await away(Duration.zero);
      expect(state().locked, isTrue);
      auth.during = () => lock().hide();
      await lock().unlock(fakeAuthTexts);
      lock().show();
      expect(state(), const AppLockState(period: LockPeriod.onActivate));
    });
  });

  group('across a restart', () {
    test('a time that has not passed does not lock', () async {
      await turnOn(LockPeriod.minutes30);
      await lock().hide();
      pass(const Duration(minutes: 29));
      await restart();
      expect(state().locked, isFalse);
    });

    test('a time that has passed locks', () async {
      await turnOn(LockPeriod.minutes30);
      await lock().hide();
      pass(const Duration(minutes: 30));
      await restart();
      expect(state().locked, isTrue);
    });

    test('an unknown moment locks', () async {
      await turnOn(LockPeriod.week1);
      await restart();
      expect(state().locked, isTrue);
    });

    test('hiding the locked app does not start the time again', () async {
      await turnOn(LockPeriod.minutes5);
      await lock().hide();
      pass(const Duration(hours: 1));
      await restart();
      expect(state().locked, isTrue);
      await lock().hide();
      lock().show();
      expect(state().locked, isTrue);
      await lock().hide();
      await restart();
      expect(state().locked, isTrue);
    });

    test('a moment of an earlier lock does not count', () async {
      await turnOn(LockPeriod.week1);
      await lock().hide();
      lock().show();
      await lock().setPeriod(LockPeriod.never);
      await turnOn(LockPeriod.week1);
      await restart();
      expect(state().locked, isTrue);
    });
  });
}
