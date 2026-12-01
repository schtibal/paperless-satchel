import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/accounts/account_store.dart';
import 'package:paperless_satchel/core/lock/app_privacy.dart';
import 'package:paperless_satchel/core/lock/auth_prompts.dart';
import 'package:paperless_satchel/core/lock/device_auth.dart';
import 'package:paperless_satchel/core/lock/lock_period.dart';

const _periodSetting = 'lock_period';
const _hiddenSetting = 'lock_hidden_at';

/// The time, which tests set.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class AppLockState extends Equatable {
  const AppLockState({
    this.loaded = true,
    this.period = LockPeriod.never,
    this.locked = false,
    this.covered = false,
  });

  /// Nothing may be shown before it is known whether to lock.
  static const loading = AppLockState(loaded: false);

  final bool loaded;
  final LockPeriod period;
  final bool locked;

  /// Nothing of the app may be seen, because it is not in use.
  final bool covered;

  bool get isOn => period != LockPeriod.never;

  AppLockState copyWith({LockPeriod? period, bool? locked, bool? covered}) =>
      AppLockState(
        loaded: loaded,
        period: period ?? this.period,
        locked: locked ?? this.locked,
        covered: covered ?? this.covered,
      );

  @override
  List<Object?> get props => [loaded, period, locked, covered];
}

final lockNotifierProvider = NotifierProvider<LockNotifier, AppLockState>(
  LockNotifier.new,
);

class LockNotifier extends Notifier<AppLockState> {
  /// When the app was hidden, while it is.
  DateTime? _hiddenAt;

  AuthPrompts get _prompts => ref.read(authPromptsProvider);

  @override
  AppLockState build() {
    final store = ref.watch(accountStoreProvider);
    if (store.value case final store?) {
      unawaited(_load(store));
      return AppLockState.loading;
    }
    // Without storage there is nothing to protect, and an error to show.
    return store.hasError && !store.isLoading
        ? const AppLockState()
        : AppLockState.loading;
  }

  Future<void> _load(AccountStore store) async {
    LockPeriod period;
    DateTime? hiddenAt;
    try {
      period = LockPeriod.parse(await store.setting(_periodSetting));
      hiddenAt = DateTime.tryParse(await store.setting(_hiddenSetting) ?? '');
    } on Exception {
      period = LockPeriod.onActivate;
    }
    if (!ref.mounted) return;
    state = AppLockState(
      period: period,
      locked: period.mustLock(
        starting: true,
        hiddenAt: hiddenAt,
        now: ref.read(clockProvider)(),
      ),
    );
    await _hideContent();
  }

  /// Turns the lock on, if the user can unlock.
  Future<AuthResult> turnOn(AuthTexts texts) async {
    final result = await _prompt(texts);
    if (result != AuthResult.success) return result;
    await setPeriod(LockPeriod.onStartup);
    return result;
  }

  /// Throws when it cannot be saved.
  Future<void> setPeriod(LockPeriod period) async {
    final store = await ref.read(accountStoreProvider.future);
    final off = period == LockPeriod.never;
    // It belongs to the lock that ends.
    if (off) await store.setSetting(_hiddenSetting, null);
    await store.setSetting(_periodSetting, off ? null : period.saved);
    if (!ref.mounted) return;
    state = state.copyWith(period: period, covered: off ? false : null);
    await _hideContent();
  }

  Future<AuthResult> unlock(AuthTexts texts) async {
    final result = await _prompt(texts);
    if (result == AuthResult.success && ref.mounted) {
      _hiddenAt = null;
      state = state.copyWith(locked: false);
    }
    return result;
  }

  Future<AuthResult> _prompt(AuthTexts texts) async {
    if (_prompts.isShown) return AuthResult.failed;
    return _prompts.show(
      () => ref.read(deviceAuthProvider).authenticate(texts),
    );
  }

  /// The app cannot be seen any more.
  Future<void> hide() async {
    cover();
    // A locked app stays locked, and its time goes on.
    if (!state.isOn || state.locked || _prompts.isShown) return;
    // Android hides the app again on the way back.
    if (_hiddenAt != null) return;
    final now = _hiddenAt = ref.read(clockProvider)();
    try {
      final store = await ref.read(accountStoreProvider.future);
      await store.setSetting(_hiddenSetting, now.toUtc().toIso8601String());
    } on Exception {
      // An earlier moment stays, which locks sooner.
    }
  }

  /// The app is about to be out of use.
  void cover() {
    if (state.isOn) state = state.copyWith(covered: true);
  }

  /// The app is in use again.
  void show() {
    final hiddenAt = _hiddenAt;
    _hiddenAt = null;
    final lock =
        hiddenAt != null &&
        state.period.mustLock(
          starting: false,
          hiddenAt: hiddenAt,
          now: ref.read(clockProvider)(),
        );
    state = state.copyWith(locked: state.locked || lock, covered: false);
  }

  Future<void> _hideContent() =>
      ref.read(appPrivacyProvider).hideContent(state.isOn);
}
