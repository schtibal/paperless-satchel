import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/domain/documents_view.dart';

const _portraitSetting = 'documents_view_portrait';
const _landscapeSetting = 'documents_view_landscape';

/// The views that the user has chosen, which are for all accounts.
final documentsViewNotifierProvider =
    AsyncNotifierProvider<DocumentsViewNotifier, ChosenViews>(
      DocumentsViewNotifier.new,
      retry: noRetry,
    );

class DocumentsViewNotifier extends AsyncNotifier<ChosenViews> {
  @override
  Future<ChosenViews> build() async {
    try {
      final store = await ref.watch(accountStoreProvider.future);
      return ChosenViews(
        portrait: DocumentsView.parse(await store.setting(_portraitSetting)),
        landscape: DocumentsView.parse(await store.setting(_landscapeSetting)),
      );
    } on Exception {
      // The browser works without.
      return const ChosenViews();
    }
  }

  /// Holds at once. Throws when it cannot be saved.
  Future<void> choose(DocumentsView view, {required bool landscape}) async {
    final chosen = state.value ?? const ChosenViews();
    state = AsyncData(chosen.choose(view, landscape: landscape));
    final store = await ref.read(accountStoreProvider.future);
    await store.setSetting(
      landscape ? _landscapeSetting : _portraitSetting,
      view.saved,
    );
  }
}
