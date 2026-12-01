import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/thumbnails_repository.dart';

/// Which thumbnail, and of which version of its document.
typedef ThumbnailKey = ({String accountId, int documentId, DateTime modified});

/// One for each account, so that its limit of downloads counts for all.
final thumbnailsRepositoryProvider =
    FutureProvider.family<ThumbnailsRepository, String>((ref, accountId) async {
      final client = ref.watch(apiClientProvider(accountId).future);
      final cache = ref.watch(fileCacheProvider(accountId).future);
      final (first, second) = await (client, cache).wait;
      return ThumbnailsRepository(client: first, cache: second);
    }, retry: noRetry);

/// The thumbnail of a document, as soon as there is one. Its download is
/// cancelled when nobody looks any more.
final thumbnailProvider = StreamProvider.autoDispose
    .family<Uint8List, ThumbnailKey>((ref, key) {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final repository = ref.watch(
        thumbnailsRepositoryProvider(key.accountId).future,
      );
      return Stream.fromFuture(repository).asyncExpand(
        (repository) => repository.thumbnail(
          key.documentId,
          modified: key.modified,
          cancel: cancel.future,
        ),
      );
    }, retry: noRetry);
