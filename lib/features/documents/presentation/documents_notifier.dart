import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/network/api_client.dart';
import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/network/result_page.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/core/storage/account_database.dart';
import 'package:paperless_satchel/features/documents/data/documents_repository.dart';
import 'package:paperless_satchel/features/documents/domain/document_summary.dart';
import 'package:paperless_satchel/features/documents/domain/documents_query.dart';
import 'package:paperless_satchel/features/documents/domain/merge_page.dart';
import 'package:paperless_satchel/features/saved_views/domain/filter_rules.dart';
import 'package:paperless_satchel/features/saved_views/presentation/saved_views_notifier.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

/// The documents that have been fetched, and whether there are more.
class DocumentsList extends Equatable {
  const DocumentsList({
    required this.documents,
    this.total,
    this.hasMore = false,
    this.loadingMore = false,
    this.error,
    this._confirmed,
    this.refreshing = false,
    this.refreshError,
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

  final int? _confirmed;

  /// How many of the first documents the server has confirmed since the list
  /// was opened. The others were saved before, and are requested again while
  /// the user scrolls towards them.
  int get confirmed => _confirmed ?? documents.length;

  /// Whether the first page is on the way, for documents that are shown.
  final bool refreshing;

  /// Why the first page could not be retrieved again.
  final Object? refreshError;

  DocumentsList copyWith({
    List<DocumentSummary>? documents,
    int? total,
    bool? hasMore,
    bool? loadingMore,
    Object? Function()? error,
    int? confirmed,
    bool? refreshing,
    Object? Function()? refreshError,
  }) => DocumentsList(
    documents: documents ?? this.documents,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    loadingMore: loadingMore ?? this.loadingMore,
    error: error == null ? this.error : error(),
    confirmed: confirmed ?? _confirmed,
    refreshing: refreshing ?? this.refreshing,
    refreshError: refreshError == null ? this.refreshError : refreshError(),
  );

  @override
  List<Object?> get props => [
    documents,
    total,
    hasMore,
    loadingMore,
    error,
    confirmed,
    refreshing,
    refreshError,
  ];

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

/// How long after the first page arrived a quiet refresh is skipped.
const _quietGap = Duration(seconds: 10);

/// How long the first page waits for the database at most.
const _savedWait = Duration(seconds: 1);

/// How many documents a page has.
const _pageSize = 50;

class DocumentsNotifier extends AsyncNotifier<DocumentsList> {
  DocumentsNotifier(this.query);

  final DocumentsQuery query;

  late ApiClient _client;
  late DocumentsRepository _repository;
  late Reconnect _reconnect;

  /// The rules and order of the saved view, for a query of one.
  ViewFilter? _filter;

  /// Where the documents of a saved view are kept.
  late Future<AccountDatabase> _database;

  /// For the requests of the current list.
  late Completer<void> _cancel;

  /// How many pages have been fetched since the first.
  int _pages = 0;

  /// Raised by each refresh, so that what was on the way is dropped.
  int _generation = 0;

  /// What is saved, with the first page on the way. Without saved documents,
  /// the first page.
  @override
  Future<DocumentsList> build() async {
    final cancel = _cancel = Completer<void>();
    final reconnect = _reconnect = Reconnect(
      _onReconnect,
      startTimer: ref.read(startTimerProvider),
    );
    ref
      ..onDispose(cancel.complete)
      ..onDispose(reconnect.cancel);
    _pages = 0;
    _running = null;
    _answered = null;
    final database = _database = ref.watch(
      accountDatabaseProvider(query.accountId).future,
    )..ignore();
    _filter = null;
    if (query.viewId case final viewId?) {
      final view = await ref.watch(
        savedViewProvider((accountId: query.accountId, viewId: viewId)).future,
      );
      final parameters = filterParameters(view.filterRules);
      _filter = (
        parameters: parameters,
        ordering: viewOrdering(
          view.sortField,
          reverse: view.sortReverse,
          parameters: parameters,
        ),
      );
    }
    final client = await ref.watch(apiClientProvider(query.accountId).future);
    _client = client;
    _repository = DocumentsRepository(client);
    final saved = await _saved(client, database);
    if (cancel.isCompleted) return DocumentsList(documents: saved);
    if (saved.isNotEmpty) {
      // The state is not there yet.
      scheduleMicrotask(() {
        if (!cancel.isCompleted) unawaited(_refresh());
      });
      return DocumentsList(documents: saved, confirmed: 0, refreshing: true);
    }
    try {
      final page = await _page(1, cancel);
      if (!cancel.isCompleted) {
        _pages = 1;
        _answered = ref.read(clockProvider)();
        _keep(page, start: 0);
      }
      reconnect.succeeded();
      return DocumentsList(
        documents: page.items,
        total: page.count,
        hasMore: page.hasNext,
      );
    } on Object catch (error) {
      if (!cancel.isCompleted) reconnect.failed(error);
      rethrow;
    }
  }

  /// What is saved for the query. None for a search, and none if the database
  /// fails or takes longer than [_savedWait], so that the server is not kept
  /// waiting.
  Future<List<DocumentSummary>> _saved(
    ApiClient client,
    Future<AccountDatabase> database,
  ) async {
    if (query.text != null) return const [];
    try {
      return await DocumentsRepository(
        client,
        database: await database.timeout(_savedWait),
      ).saved(query);
    } on Object {
      // The server has them too.
      return const [];
    }
  }

  /// Fetches the first page again, and keeps what is shown meanwhile. Completes
  /// when it has arrived or failed; one that is asked for meanwhile is the same.
  /// A [quiet] one is skipped soon after the first page arrived. After a failure
  /// of the first page, starts again.
  Future<void> refresh({bool quiet = false}) async {
    if (_current == null) {
      if (state.hasError && !state.isLoading) ref.invalidateSelf();
      return;
    }
    final answered = _answered;
    if (quiet &&
        answered != null &&
        ref.read(clockProvider)().difference(answered) < _quietGap) {
      return;
    }
    return _refresh();
  }

  /// Fetches the next page, if there is one. Does nothing while one is on the
  /// way, while the first is, and after a failure.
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

  void _onReconnect() {
    final list = _current;
    if (list == null) {
      if (state.hasError) ref.invalidateSelf();
    } else if (list.refreshError != null) {
      unawaited(_refresh());
    } else if (list.error != null) {
      retryMore();
    }
  }

  Future<ResultPage<DocumentSummary>> _page(
    int number,
    Completer<void> cancel,
  ) => _repository.page(
    number,
    pageSize: _pageSize,
    correspondentId: query.correspondentId,
    tagId: query.tagId,
    text: query.text,
    filter: _filter,
    cancel: cancel.future,
  );

  /// Puts [page] in place in [shown]: by position for a saved view, whose order
  /// cannot be compared here, otherwise by when they were added.
  (List<DocumentSummary>, int) _merge(
    List<DocumentSummary> shown,
    ResultPage<DocumentSummary> page, {
    required int start,
  }) => _filter == null
      ? mergePage(shown, page.items, first: start == 0, last: !page.hasNext)
      : mergeAt(
          shown,
          page.items,
          start: start,
          last: !page.hasNext,
          idOf: (document) => document.id,
        );

  /// Keeps which documents a saved view has from [start].
  void _keep(ResultPage<DocumentSummary> page, {required int start}) {
    final viewId = query.viewId;
    if (viewId == null) return;
    unawaited(() async {
      try {
        final database = await _database.timeout(_savedWait);
        await DocumentsRepository(_client, database: database).keepOfView(
          viewId,
          [for (final document in page.items) document.id],
          start: start,
          last: !page.hasNext,
        );
      } on Object {
        // Only the device lacks them.
      }
    }());
  }

  /// The refresh that is on the way.
  Future<void>? _running;

  /// When the first page last arrived.
  DateTime? _answered;

  Future<void> _refresh() {
    if (_running case final running?) return running;
    if (_current == null) return Future.value();
    final running = _running = _fetchFirst();
    return running.whenComplete(() {
      if (identical(_running, running)) _running = null;
    });
  }

  Future<void> _fetchFirst() async {
    final list = _current!;
    final cancel = _cancel;
    final generation = ++_generation;
    state = AsyncData(
      list.copyWith(
        refreshing: true,
        refreshError: () => null,
        loadingMore: false,
        error: () => null,
      ),
    );
    try {
      final page = await _page(1, cancel);
      if (cancel.isCompleted || generation != _generation) return;
      final current = _current;
      if (current == null) return;
      _pages = 1;
      _answered = ref.read(clockProvider)();
      _keep(page, start: 0);
      final (documents, confirmed) = _merge(current.documents, page, start: 0);
      state = AsyncData(
        current.copyWith(
          documents: documents,
          confirmed: confirmed,
          total: page.count,
          hasMore: page.hasNext,
          refreshing: false,
        ),
      );
      _reconnect.succeeded();
    } on Object catch (error) {
      if (cancel.isCompleted || generation != _generation) return;
      final current = _current;
      if (current == null) return;
      state = AsyncData(
        current.copyWith(refreshing: false, refreshError: () => error),
      );
      _reconnect.failed(error);
    }
  }

  Future<void> _fetch(DocumentsList list) async {
    if (!list.hasMore || list.loadingMore || list.refreshing) return;
    final cancel = _cancel;
    final generation = _generation;
    state = AsyncData(list.copyWith(loadingMore: true, error: () => null));
    DocumentsList Function(DocumentsList list) result;
    Object? failure;
    final start = _pages * _pageSize;
    try {
      final page = await _page(_pages + 1, cancel);
      if (!cancel.isCompleted && generation == _generation) {
        _keep(page, start: start);
      }
      result = (list) {
        final (documents, confirmed) = _merge(
          list.documents,
          page,
          start: start,
        );
        return list.copyWith(
          documents: documents,
          confirmed: confirmed,
          total: page.count,
          hasMore: page.hasNext,
        );
      };
    } on NotFoundException {
      // Documents were deleted in the meantime.
      result = (list) => list.copyWith(hasMore: false);
    } on Object catch (error) {
      failure = error;
      result = (list) => list.copyWith(error: () => error);
    }
    // Nobody looks any more, or there is a new list, or a refresh.
    if (cancel.isCompleted || generation != _generation) return;
    final current = _current;
    if (current == null) return;
    if (failure == null) {
      _pages++;
    } else {
      _reconnect.failed(failure);
    }
    state = AsyncData(result(current).copyWith(loadingMore: false));
  }
}
