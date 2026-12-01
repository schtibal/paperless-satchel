import 'package:flutter_test/flutter_test.dart';

import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';
import 'package:paperless_satchel/features/lock/presentation/lock_page.dart';
import 'package:paperless_satchel/l10n/generated/app_localizations_en.dart';

import '../../../support/fake_lock.dart';
import '../../../support/layouts.dart';
import '../../../support/pump_app.dart';

final _l10n = AppLocalizationsEn();

void main() {
  late FakeLock lock;

  setUp(() {
    lock = FakeLock(
      const AppLockState(period: LockPeriod.onStartup, locked: true),
    );
  });

  Future<void> pump(WidgetTester tester) => tester.pumpApp(
    const LockPage(),
    overrides: [lockNotifierProvider.overrideWith(() => lock)],
  );

  testWidgets('prompts once by itself', (tester) async {
    await pump(tester);
    expect(find.text(_l10n.lockTitle), findsOneWidget);
    expect(lock.calls, ['unlock']);
  });

  testWidgets('says that it failed, and prompts again', (tester) async {
    lock.result = AuthResult.failed;
    await pump(tester);
    expect(find.text(_l10n.unlockFailed), findsOneWidget);
    lock.result = AuthResult.success;
    await tester.tap(find.text(_l10n.unlock));
    await tester.pumpAndSettle();
    expect(lock.calls, ['unlock', 'unlock']);
    expect(find.text(_l10n.unlockFailed), findsNothing);
  });

  testWidgets('says that there is no screen lock', (tester) async {
    lock.result = AuthResult.unavailable;
    await pump(tester);
    expect(find.text(_l10n.lockUnavailable), findsOneWidget);
    expect(find.text(_l10n.unlock), findsOneWidget);
  });

  for (final result in [AuthResult.failed, AuthResult.unavailable]) {
    group(result.name, () {
      testLayouts(
        () => const LockPage(),
        overrides: () => [
          lockNotifierProvider.overrideWith(() => lock..result = result),
        ],
      );
    });
  }
}
