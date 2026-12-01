import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_switch.dart';
import 'package:paperless_satchel/features/settings/presentation/settings_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_device_auth.dart';
import '../../../support/fake_lock.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late FakeLock lock;
  late FakeDeviceAuth auth;

  setUp(() {
    lock = FakeLock();
    auth = FakeDeviceAuth();
  });

  List<Override> overrides() => [
    lockNotifierProvider.overrideWith(() => lock),
    deviceAuthProvider.overrideWithValue(auth),
  ];

  Future<void> pump(WidgetTester tester) =>
      tester.pumpApp(const SettingsPage(), overrides: overrides());

  Slider slider(WidgetTester tester) =>
      tester.widget<Slider>(find.byType(Slider));

  Future<void> slideTo(WidgetTester tester, LockPeriod period) async {
    final widget = slider(tester);
    widget.onChanged!(period.index.toDouble());
    await tester.pump();
    widget.onChangeEnd!(period.index.toDouble());
    await tester.pumpAndSettle();
  }

  testWidgets('has the switch and the slider', (tester) async {
    await pump(tester);
    expect(find.widgetWithText(AppBar, _l10n.menuSettings), findsOneWidget);
    expect(find.byType(LockSwitch), findsOneWidget);
    expect(find.text(_l10n.lockWhen), findsOneWidget);
  });

  testWidgets('the slider is at never, and fixed, while the lock is off', (
    tester,
  ) async {
    await pump(tester);
    expect(slider(tester).value, LockPeriod.never.index);
    expect(slider(tester).onChanged, isNull);
    expect(find.text(_l10n.lockNever), findsOneWidget);
  });

  testWidgets('turning on moves the slider to on startup', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    expect(slider(tester).value, LockPeriod.onStartup.index);
    expect(slider(tester).onChanged, isNotNull);
    expect(find.text(_l10n.lockOnStartup), findsOneWidget);
  });

  testWidgets('every setting can be chosen, with its name', (tester) async {
    lock = FakeLock(const AppLockState(period: LockPeriod.onStartup));
    await pump(tester);
    for (final (period, name) in [
      (LockPeriod.onActivate, 'On activate'),
      (LockPeriod.onStartup, 'On startup'),
      (LockPeriod.minutes5, '5 minutes'),
      (LockPeriod.minutes30, '30 minutes'),
      (LockPeriod.hours4, '4 hours'),
      (LockPeriod.hours12, '12 hours'),
      (LockPeriod.day1, '1 day'),
      (LockPeriod.days3, '3 days'),
      (LockPeriod.week1, '1 week'),
    ]) {
      await slideTo(tester, period);
      expect(lock.calls.last, 'setPeriod ${period.name}');
      expect(find.text(name), findsOneWidget);
    }
  });

  testWidgets('never turns the lock off', (tester) async {
    lock = FakeLock(const AppLockState(period: LockPeriod.hours4));
    await pump(tester);
    await slideTo(tester, LockPeriod.never);
    expect(lock.calls, ['setPeriod never']);
    expect(slider(tester).onChanged, isNull);
  });

  testWidgets('a setting that is not saved goes back, and says so', (
    tester,
  ) async {
    lock = FakeLock(const AppLockState(period: LockPeriod.hours4))
      ..error = Exception();
    await pump(tester);
    await slideTo(tester, LockPeriod.week1);
    expect(slider(tester).value, LockPeriod.hours4.index);
    expect(find.text(_l10n.settingNotSaved), findsOneWidget);
  });

  testWidgets('says that there are no settings without a screen lock', (
    tester,
  ) async {
    auth.available = false;
    await pump(tester);
    expect(find.byType(Slider), findsNothing);
    expect(find.text(_l10n.lockNeedsScreenLock), findsOneWidget);
  });

  testLayouts(() => const SettingsPage(), overrides: overrides);

  group('on', () {
    testLayouts(
      () => const SettingsPage(),
      overrides: () {
        lock = FakeLock(const AppLockState(period: LockPeriod.minutes30));
        return overrides();
      },
    );
  });
}
