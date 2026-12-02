import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_notifier.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

/// The correspondents of the documents that a query asks for, by ID. One that is
/// on the way is not there. Null for one that the user may not see, or that could
/// not be loaded. Those on the device come first, if all of a page are there.
final correspondentNamesProvider = StreamProvider.autoDispose
    .family<Map<int, String?>, DocumentsQuery>((ref, query) {
      final client = ref.watch(apiClientProvider(query.accountId).future);
      final database = _database(ref, query.accountId);
      return _names(
        ref,
        query,
        idsOf: (document) => [?document.correspondentId],
        fetch: (ids, cancel) async* {
          yield* NamesRepository(
            await client,
            database: await database,
          ).savedThenNew(ids, cancel: cancel);
        },
      );
    }, retry: noRetry);

/// The tags of the documents that a query asks for, as the correspondents.
final documentTagsProvider = StreamProvider.autoDispose
    .family<Map<int, DocumentTag?>, DocumentsQuery>((ref, query) {
      final client = ref.watch(apiClientProvider(query.accountId).future);
      final database = _database(ref, query.accountId);
      return _names(
        ref,
        query,
        idsOf: (document) => document.tagIds,
        fetch: (ids, cancel) async* {
          yield* NamesRepository(
            await client,
            database: await database,
          ).tagsSavedThenNew(ids, cancel: cancel);
        },
      );
    }, retry: noRetry);

/// Fetches what the documents of [query] have, as they arrive. Asks for nothing
/// twice, and for one page after another. Those that failed for lack of a
/// connection are asked for again with the next documents.
Stream<Map<int, T?>> _names<T extends Object>(
  Ref ref,
  DocumentsQuery query, {
  required Iterable<int> Function(DocumentSummary document) idsOf,
  required Stream<Map<int, T>> Function(Set<int> ids, Future<void> cancel)
  fetch,
}) {
  final cancel = Completer<void>();
  final asked = <int>{};
  final arrived = StreamController<Set<int>>();
  List<DocumentSummary>? last;
  ref
    ..onDispose(cancel.complete)
    ..onDispose(arrived.close)
    ..listen(documentsNotifierProvider(query), fireImmediately: true, (
      _,
      state,
    ) {
      if (state.isLoading || state.hasError) return;
      final documents = state.requireValue.documents;
      if (identical(documents, last)) return;
      last = documents;
      arrived.add({
        for (final document in documents)
          for (final id in idsOf(document))
            if (asked.add(id)) id,
      });
    });
  return _arriving(
    arrived.stream,
    (ids) => fetch(ids, cancel.future),
    onOffline: asked.removeAll,
  );
}

Stream<Map<int, T?>> _arriving<T extends Object>(
  Stream<Set<int>> arrived,
  Stream<Map<int, T>> Function(Set<int> ids) fetch, {
  required void Function(Set<int> ids) onOffline,
}) async* {
  var known = <int, T?>{};
  await for (final ids in arrived) {
    if (ids.isEmpty) {
      yield known;
      continue;
    }
    try {
      await for (final names in fetch(ids)) {
        yield known = {...known, for (final id in ids) id: names[id]};
      }
    } on Object catch (error) {
      if (isConnectionError(error)) onOffline(ids);
      // Documents are shown without.
      yield known = {for (final id in ids) id: null, ...known};
    }
  }
}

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

/// Which tag of which account.
typedef TagKey = ({String accountId, int tagId});

/// The name of a tag. Null if the user may not see it.
final tagNameProvider = FutureProvider.autoDispose.family<String?, TagKey>((
  ref,
  key,
) async {
  final cancel = Completer<void>();
  ref.onDispose(cancel.complete);
  final client = ref.watch(apiClientProvider(key.accountId).future);
  final database = _database(ref, key.accountId);
  return NamesRepository(
    await client,
    database: await database,
  ).tag(key.tagId, cancel: cancel.future);
}, retry: noRetry);

/// Which document type of which account.
typedef DocumentTypeKey = ({String accountId, int documentTypeId});

/// The name of a document type. Null if the user may not see it.
final documentTypeNameProvider = FutureProvider.autoDispose
    .family<String?, DocumentTypeKey>((ref, key) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = ref.watch(apiClientProvider(key.accountId).future);
      final database = _database(ref, key.accountId);
      return NamesRepository(
        await client,
        database: await database,
      ).documentType(key.documentTypeId, cancel: cancel.future);
    }, retry: noRetry);

/// Null if it cannot be opened. The names are on the server too.
Future<AccountDatabase?> _database(Ref ref, String accountId) => ref
    .watch(accountDatabaseProvider(accountId).future)
    .then<AccountDatabase?>(
      (database) => database,
      onError: (Object _) => null,
    );
