import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';

const _setting = 'menu_saved_views_collapsed';

/// Whether Saved views is expanded in the main menu, for all accounts. Expanded
/// until the user collapses it.
final viewsExpandedNotifierProvider =
    AsyncNotifierProvider<ViewsExpandedNotifier, bool>(
      ViewsExpandedNotifier.new,
      retry: noRetry,
    );

class ViewsExpandedNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    try {
      final store = await ref.watch(accountStoreProvider.future);
      return await store.setting(_setting) == null;
    } on Object {
      // The menu works without.
      return true;
    }
  }

  /// Holds at once. What cannot be saved holds until the app ends.
  Future<void> toggle() async {
    final expanded = !(state.value ?? true);
    state = AsyncData(expanded);
    try {
      final store = await ref.read(accountStoreProvider.future);
      await store.setSetting(_setting, expanded ? null : 'true');
    } on Object {
      // It is only a preference.
    }
  }
}
