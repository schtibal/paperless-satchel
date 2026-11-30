import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/document_files_repository.dart';

/// Which document, and which version of it.
typedef DocumentKey = ({String accountId, int documentId, DateTime modified});

final documentFilesRepositoryProvider =
    FutureProvider.family<DocumentFilesRepository, String>((
      ref,
      accountId,
    ) async {
      final client = ref.watch(apiClientProvider(accountId).future);
      final cache = ref.watch(fileCacheProvider(accountId).future);
      final (first, second) = await (client, cache).wait;
      return DocumentFilesRepository(client: first, cache: second);
    }, retry: noRetry);

/// The file of a document, and the progress of its download until there is one.
/// The download is cancelled when nobody looks any more.
final documentFileProvider = StreamProvider.autoDispose
    .family<DocumentFileState, DocumentKey>((ref, key) {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final repository = ref.watch(
        documentFilesRepositoryProvider(key.accountId).future,
      );
      return Stream.fromFuture(repository).asyncExpand(
        (repository) => repository.document(
          key.documentId,
          modified: key.modified,
          cancel: cancel.future,
        ),
      );
    }, retry: noRetry);
