import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_tag.dart';
import 'package:paperless_satchel/features/documents/presentation/documents_provider.dart';

/// The correspondents of the documents of an account, by ID.
final correspondentNamesProvider = FutureProvider.autoDispose
    .family<Map<int, String>, String>((ref, accountId) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = ref.watch(apiClientProvider(accountId).future);
      final page = await ref.watch(documentsProvider(accountId).future);
      final ids = {
        for (final document in page.items) ?document.correspondentId,
      };
      return NamesRepository(await client)
          .correspondents(ids, cancel: cancel.future);
    }, retry: noRetry);

/// The tags of the documents of an account, by ID.
final documentTagsProvider = FutureProvider.autoDispose
    .family<Map<int, DocumentTag>, String>((ref, accountId) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = ref.watch(apiClientProvider(accountId).future);
      final page = await ref.watch(documentsProvider(accountId).future);
      final ids = {for (final document in page.items) ...document.tagIds};
      return NamesRepository(await client).tags(ids, cancel: cancel.future);
    }, retry: noRetry);
