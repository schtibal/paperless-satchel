import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/tags/domain/tags_mode.dart';

const _setting = 'tags_mode';

/// How the user wants to see tags, which is for all accounts.
final tagsModeNotifierProvider =
    AsyncNotifierProvider<TagsModeNotifier, TagsMode>(
      TagsModeNotifier.new,
      retry: noRetry,
    );

class TagsModeNotifier extends AsyncNotifier<TagsMode> {
  @override
  Future<TagsMode> build() async {
    try {
      final store = await ref.watch(accountStoreProvider.future);
      return TagsMode.parse(await store.setting(_setting));
    } on Exception {
      // The page works without.
      return TagsMode.list;
    }
  }

  /// Holds at once. Throws when it cannot be saved.
  Future<void> choose(TagsMode mode) async {
    state = AsyncData(mode);
    final store = await ref.read(accountStoreProvider.future);
    await store.setSetting(_setting, mode.saved);
  }
}
