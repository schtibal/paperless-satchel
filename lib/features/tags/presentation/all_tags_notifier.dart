import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/tags/data/tags_repository.dart';
import 'package:paperless_satchel/shared/whole_list_notifier.dart';

/// An error while the account is logged out.
final tagsRepositoryProvider = FutureProvider.family<TagsRepository, String>((
  ref,
  accountId,
) async {
  final client = ref.watch(apiClientProvider(accountId).future);
  final database = ref.watch(accountDatabaseProvider(accountId).future);
  final (first, second) = await (client, database).wait;
  return TagsRepository(client: first, database: second);
}, retry: noRetry);

/// All tags of the account with an ID, while somebody looks at them.
final allTagsNotifierProvider = NotifierProvider.autoDispose
    .family<AllTagsNotifier, WholeListState<DocumentTag>, String>(
      AllTagsNotifier.new,
    );

class AllTagsNotifier extends WholeListNotifier<DocumentTag> {
  AllTagsNotifier(this.accountId);

  final String accountId;

  @override
  Future<WholeListSource<DocumentTag>> watchSource() async {
    final repository = await ref.watch(
      tagsRepositoryProvider(accountId).future,
    );
    return (
      cached: repository.cached,
      fetch: (Future<void> cancel) => repository.fetch(cancel: cancel),
    );
  }

  @override
  int idOf(DocumentTag item) => item.id;
}
