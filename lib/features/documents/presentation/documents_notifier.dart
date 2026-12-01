import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';

/// The documents that have been fetched, and whether there are more.
class DocumentsList extends Equatable {
  const DocumentsList({
    required this.documents,
    this.total,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
  });

  final List<DocumentSummary> documents;

  /// How many the server has. Null if that is not known.
  final int? total;

  /// Whether the server has more.
  final bool hasMore;

  /// Whether more are on the way.
  final bool loadingMore;

  /// Why the last request for more failed.
  final Object? error;

  DocumentsList copyWith({
    List<DocumentSummary>? documents,
    int? total,
    bool? hasMore,
    bool? loadingMore,
    Object? Function()? error,
  }) => DocumentsList(
    documents: documents ?? this.documents,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [documents, total, hasMore, loadingMore, error];

  // Titles stay out of logs.
  @override
  bool get stringify => false;
}

/// The documents that a query asks for, while somebody looks at them.
final documentsNotifierProvider = AsyncNotifierProvider.autoDispose
    .family<DocumentsNotifier, DocumentsList, DocumentsQuery>(
      DocumentsNotifier.new,
      retry: noRetry,
    );

class DocumentsNotifier extends AsyncNotifier<DocumentsList> {
  DocumentsNotifier(this.query);

  final DocumentsQuery query;

  late DocumentsRepository _repository;

  /// For the requests of the current list.
  late Completer<void> _cancel;

  /// How many have been fetched.
  int _pages = 0;

  /// The first page.
  @override
  Future<DocumentsList> build() async {
    final cancel = _cancel = Completer<void>();
    ref.onDispose(cancel.complete);
    final client = await ref.watch(apiClientProvider(query.accountId).future);
    final repository = DocumentsRepository(client);
    final page = await repository.page(
      1,
      correspondentId: query.correspondentId,
      tagId: query.tagId,
      text: query.text,
      cancel: cancel.future,
    );
    if (!cancel.isCompleted) {
      _repository = repository;
      _pages = 1;
    }
    return DocumentsList(
      documents: page.items,
      total: page.count,
      hasMore: page.hasNext,
    );
  }

  /// Fetches the next page, if there is one. Does nothing while one is on the way,
  /// and after a failure.
  void fetchMore() {
    if (_current case final list? when list.error == null) {
      unawaited(_fetch(list));
    }
  }

  /// Fetches the next page after a failure.
  void retryMore() {
    if (_current case final list? when list.error != null) {
      unawaited(_fetch(list));
    }
  }

  /// Null while the first page is on the way, or when it failed.
  DocumentsList? get _current =>
      state.isLoading || state.hasError ? null : state.value;

  Future<void> _fetch(DocumentsList list) async {
    if (!list.hasMore || list.loadingMore) return;
    final cancel = _cancel;
    final loading = list.copyWith(loadingMore: true, error: () => null);
    state = AsyncData(loading);
    DocumentsList result;
    try {
      final page = await _repository.page(
        _pages + 1,
        correspondentId: query.correspondentId,
        tagId: query.tagId,
        text: query.text,
        cancel: cancel.future,
      );
      result = _withPage(loading, page);
      if (!cancel.isCompleted) _pages++;
    } on NotFoundException {
      // Documents were deleted in the meantime.
      result = loading.copyWith(hasMore: false);
    } on Object catch (error) {
      result = loading.copyWith(error: () => error);
    }
    // Nobody looks any more, or there is a new list.
    if (cancel.isCompleted) return;
    state = AsyncData(result.copyWith(loadingMore: false));
  }

  /// Documents that were added in the meantime move others to the next page,
  /// so some can be there already.
  static DocumentsList _withPage(
    DocumentsList list,
    ResultPage<DocumentSummary> page,
  ) {
    final ids = {for (final document in list.documents) document.id};
    return list.copyWith(
      documents: [
        ...list.documents,
        for (final document in page.items)
          if (ids.add(document.id)) document,
      ],
      total: page.count,
      hasMore: page.hasNext,
    );
  }
}
