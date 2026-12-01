import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';

/// The correspondents of the documents that a query asks for, by ID. Those on the
/// device first, if all are there.
final correspondentNamesProvider = StreamProvider.autoDispose
    .family<Map<int, String>, DocumentsQuery>((ref, query) {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = ref.watch(apiClientProvider(query.accountId).future);
      final database = _database(ref, query.accountId);
      final page = ref.watch(documentsProvider(query).future);
      return Stream.fromFuture(page).asyncExpand((page) async* {
        final ids = {
          for (final document in page.items) ?document.correspondentId,
        };
        yield* NamesRepository(
          await client,
          database: await database,
        ).savedThenNew(ids, cancel: cancel.future);
      });
    }, retry: noRetry);

/// The tags of the documents that a query asks for, by ID.
final documentTagsProvider = FutureProvider.autoDispose
    .family<Map<int, DocumentTag>, DocumentsQuery>((ref, query) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = ref.watch(apiClientProvider(query.accountId).future);
      final page = await ref.watch(documentsProvider(query).future);
      final ids = {for (final document in page.items) ...document.tagIds};
      return NamesRepository(await client).tags(ids, cancel: cancel.future);
    }, retry: noRetry);

/// Which correspondent of which account.
typedef CorrespondentKey = ({String accountId, int correspondentId});

/// The name of a correspondent. Null if the user may not see it.
final correspondentNameProvider = FutureProvider.autoDispose
    .family<String?, CorrespondentKey>((ref, key) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = ref.watch(apiClientProvider(key.accountId).future);
      final database = _database(ref, key.accountId);
      return NamesRepository(
        await client,
        database: await database,
      ).correspondent(key.correspondentId, cancel: cancel.future);
    }, retry: noRetry);

/// Null if it cannot be opened. The names are on the server too.
Future<AccountDatabase?> _database(Ref ref, String accountId) => ref
    .watch(accountDatabaseProvider(accountId).future)
    .then<AccountDatabase?>(
      (database) => database,
      onError: (Object _) => null,
    );
