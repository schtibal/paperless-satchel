import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_switch.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_device_auth.dart';
import '../../../support/fake_lock.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late FakeLock lock;
  late FakeDeviceAuth auth;

  setUp(() {
    lock = FakeLock();
    auth = FakeDeviceAuth();
  });

  Future<void> pump(WidgetTester tester) => tester.pumpApp(
    const Scaffold(body: LockSwitch()),
    overrides: [
      lockNotifierProvider.overrideWith(() => lock),
      deviceAuthProvider.overrideWithValue(auth),
    ],
  );

  bool isOn(WidgetTester tester) =>
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value;

  Future<void> tap(WidgetTester tester) async {
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
  }

  testWidgets('is off at first, and can be turned on', (tester) async {
    await pump(tester);
    expect(isOn(tester), isFalse);
    await tap(tester);
    expect(lock.calls, ['turnOn']);
    expect(isOn(tester), isTrue);
  });

  testWidgets('stays off, and says so', (tester) async {
    lock.result = AuthResult.failed;
    await pump(tester);
    await tap(tester);
    expect(isOn(tester), isFalse);
    expect(find.text(_l10n.lockNotTurnedOn), findsOneWidget);
  });

  testWidgets('can be turned off', (tester) async {
    lock = FakeLock(const AppLockState(period: LockPeriod.hours4));
    await pump(tester);
    expect(isOn(tester), isTrue);
    await tap(tester);
    expect(lock.calls, ['setPeriod never']);
    expect(isOn(tester), isFalse);
  });

  testWidgets('says when it could not be saved', (tester) async {
    lock = FakeLock(const AppLockState(period: LockPeriod.hours4))
      ..error = Exception();
    await pump(tester);
    await tap(tester);
    expect(isOn(tester), isTrue);
    expect(find.text(_l10n.settingNotSaved), findsOneWidget);
  });

  testWidgets('is not there without a screen lock', (tester) async {
    auth.available = false;
    await pump(tester);
    expect(find.byType(SwitchListTile), findsNothing);
  });

  testWidgets('is there without a screen lock when the lock is on', (
    tester,
  ) async {
    auth.available = false;
    lock = FakeLock(const AppLockState(period: LockPeriod.hours4));
    await pump(tester);
    expect(isOn(tester), isTrue);
  });
}
