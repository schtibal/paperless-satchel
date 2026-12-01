import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';

/// The first page of the documents that a query asks for.
final documentsProvider = FutureProvider.autoDispose
    .family<ResultPage<DocumentSummary>, DocumentsQuery>((ref, query) async {
      final cancel = Completer<void>();
      ref.onDispose(cancel.complete);
      final client = await ref.watch(apiClientProvider(query.accountId).future);
      return DocumentsRepository(
        client,
      ).page(1, correspondentId: query.correspondentId, cancel: cancel.future);
    }, retry: noRetry);
