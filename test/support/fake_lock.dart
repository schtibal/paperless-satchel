import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';

/// Has the state that a test gives it, and remembers what is asked of it.
class FakeLock extends LockNotifier {
  FakeLock([this._initial = const AppLockState()]);

  final AppLockState _initial;
  final calls = <String>[];
  AuthResult result = AuthResult.success;

  /// What saving throws, if anything.
  Exception? error;

  @override
  AppLockState build() => _initial;

  void become(AppLockState value) => state = value;

  @override
  Future<AuthResult> turnOn(AuthTexts texts) async {
    calls.add('turnOn');
    if (result == AuthResult.success) {
      state = state.copyWith(period: LockPeriod.onStartup);
    }
    return result;
  }

  @override
  Future<void> setPeriod(LockPeriod period) async {
    calls.add('setPeriod ${period.name}');
    if (error case final error?) throw error;
    state = state.copyWith(period: period);
  }

  @override
  Future<AuthResult> unlock(AuthTexts texts) async {
    calls.add('unlock');
    if (result == AuthResult.success) state = state.copyWith(locked: false);
    return result;
  }

  @override
  Future<void> hide() async => calls.add('hide');

  @override
  void cover() => calls.add('cover');

  @override
  void show() => calls.add('show');
}
