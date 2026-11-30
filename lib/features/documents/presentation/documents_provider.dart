import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';

/// The first page of the documents of the account with an ID.
final documentsProvider = FutureProvider.autoDispose
    .family<ResultPage<DocumentSummary>, String>((ref, accountId) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = await ref.watch(apiClientProvider(accountId).future);
      return DocumentsRepository(client).page(1, cancel: cancel.future);
    }, retry: noRetry);
