import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/lock/lock_notifier.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/saved_views/data/saved_views_repository.dart';
import 'package:paperless_satchel/features/saved_views/domain/saved_view.dart';
import 'package:paperless_satchel/features/saved_views/domain/server_user.dart';
import 'package:paperless_satchel/features/saved_views/domain/view_settings.dart';

/// The view is not on the server, or the user may no longer see it.
class ViewGoneException implements Exception {
  const ViewGoneException();
}

/// The saved views of an account, as far as they are known.
class SavedViewsState extends Equatable {
  const SavedViewsState({
    this.views = const [],
    this.settings = const ViewSettings(),
    this.user = const ServerUser(),
    this.counts = const {},
    this.read = false,
    this.fetched = false,
    this.loading = true,
    this.error,
  });

  /// In the order of the server.
  final List<SavedView> views;
  final ViewSettings settings;

  /// Who is logged in, as far as that is known.
  final ServerUser user;

  /// How many documents each view has, by ID, where that is known.
  final Map<int, int> counts;

  /// Whether what the device has has been read.
  final bool read;

  /// Whether the server has answered since the app started.
  final bool fetched;

  /// Whether the server is being asked.
  final bool loading;

  /// Why the server could not be asked the last time.
  final Object? error;

  /// The views in the sidebar, in the user's order.
  List<SavedView> get sidebar => settings.sidebar(views);

  SavedView? byId(int id) => views.where((view) => view.id == id).firstOrNull;

  SavedViewsState copyWith({
    List<SavedView>? views,
    ViewSettings? settings,
    ServerUser? user,
    Map<int, int>? counts,
    bool? read,
    bool? fetched,
    bool? loading,
    Object? Function()? error,
  }) => SavedViewsState(
    views: views ?? this.views,
    settings: settings ?? this.settings,
    user: user ?? this.user,
    counts: counts ?? this.counts,
    read: read ?? this.read,
    fetched: fetched ?? this.fetched,
    loading: loading ?? this.loading,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    views,
    settings,
    user,
    counts,
    read,
    fetched,
    loading,
    error,
  ];

  // Names and rules are personal.
  @override
  bool get stringify => false;
}

/// An error while the account is logged out.
final savedViewsRepositoryProvider =
    FutureProvider.family<SavedViewsRepository, String>((ref, accountId) async {
      final client = ref.watch(apiClientProvider(accountId).future);
      final database = ref.watch(accountDatabaseProvider(accountId).future);
      final (first, second) = await (client, database).wait;
      return SavedViewsRepository(client: first, database: second);
    }, retry: noRetry);

/// The saved views of the account with an ID. What the device has comes first,
/// then what the server has. Kept while the app runs.
final savedViewsNotifierProvider =
    NotifierProvider.family<SavedViewsNotifier, SavedViewsState, String>(
      SavedViewsNotifier.new,
    );

/// How long after the server answered a quiet refresh is skipped.
const _quietGap = Duration(seconds: 10);

class SavedViewsNotifier extends Notifier<SavedViewsState> {
  SavedViewsNotifier(this.accountId);

  final String accountId;

  late Future<SavedViewsRepository> _repository;

  /// Completed when the views are no longer wanted, or another refresh
  /// starts again.
  Completer<void> _cancel = Completer<void>();

  /// The refresh that is on the way.
  Future<void>? _running;

  /// When the server last answered.
  DateTime? _answered;

  @override
  SavedViewsState build() {
    final repository = _repository = ref.watch(
      savedViewsRepositoryProvider(accountId).future,
    );
    // Nobody may be listening yet.
    repository.ignore();
    final cancel = _cancel = Completer<void>();
    ref.onDispose(cancel.complete);
    _running = null;
    _answered = null;
    // The state is not there yet.
    scheduleMicrotask(() {
      if (!cancel.isCompleted) unawaited(_start(cancel));
    });
    return const SavedViewsState();
  }

  Future<void> _start(Completer<void> cancel) async {
    try {
      final cached = await (await _repository).cached();
      if (cancel.isCompleted) return;
      state = state.copyWith(
        views: cached.views,
        counts: cached.counts,
        settings: cached.settings,
        user: cached.user,
        read: true,
      );
    } on Object {
      if (cancel.isCompleted) return;
      // The server has them too.
      state = state.copyWith(read: true);
    }
    await refresh();
  }

  /// Asks the server for the views, the user's settings and then the counts.
  /// One that is asked for meanwhile is the same. A [quiet] one is skipped
  /// soon after the server answered.
  Future<void> refresh({bool quiet = false}) {
    if (_running case final running?) return running;
    final answered = _answered;
    if (quiet &&
        answered != null &&
        ref.read(clockProvider)().difference(answered) < _quietGap) {
      return Future.value();
    }
    final running = _running = _fetch(_cancel);
    return running.whenComplete(() {
      if (identical(_running, running)) _running = null;
    });
  }

  Future<void> _fetch(Completer<void> cancel) async {
    state = state.copyWith(loading: true, error: () => null);
    final SavedViewsRepository repository;
    final List<SavedView> views;
    final ViewSettings settings;
    final ServerUser user;
    try {
      repository = await _repository;
      // At the same time. The error of the views is the one that is kept.
      final asked = repository.fetchSettings(cancel: cancel.future)..ignore();
      views = await repository.fetchViews(cancel: cancel.future);
      (settings, user) = await asked;
    } on Object catch (error) {
      if (cancel.isCompleted) return;
      state = state.copyWith(loading: false, error: () => error);
      return;
    }
    if (cancel.isCompleted) return;
    _answered = ref.read(clockProvider)();
    final ids = {for (final view in views) view.id};
    state = state.copyWith(
      views: views,
      settings: settings,
      user: user,
      counts: {
        for (final MapEntry(:key, :value) in state.counts.entries)
          if (ids.contains(key)) key: value,
      },
      fetched: true,
      loading: false,
    );
    if (settings.showCounts) {
      _count(repository, settings.sidebar(views), cancel);
    }
  }

  /// Counts the documents of [views], each on its own. One that fails keeps
  /// the count that is there.
  void _count(
    SavedViewsRepository repository,
    List<SavedView> views,
    Completer<void> cancel,
  ) {
    for (final view in views) {
      unawaited(() async {
        try {
          final count = await repository.fetchCount(
            view,
            cancel: cancel.future,
          );
          if (cancel.isCompleted) return;
          state = state.copyWith(counts: {...state.counts, view.id: count});
        } on Object {
          // The count is left out.
        }
      }());
    }
  }
}

/// Which view of which account.
typedef ViewKey = ({String accountId, int viewId});

/// A saved view, once it is known. [ViewGoneException] when the server does
/// not have it.
final savedViewProvider = FutureProvider.autoDispose.family<SavedView, ViewKey>(
  (ref, key) {
    final (:view, :settled, :error) = ref.watch(
      savedViewsNotifierProvider(key.accountId).select(
        (state) => (
          view: state.byId(key.viewId),
          // Nothing more will come until the next refresh.
          settled: state.fetched || (state.read && !state.loading),
          error: state.fetched ? null : state.error,
        ),
      ),
    );
    if (view != null) return Future.value(view);
    if (!settled) return Completer<SavedView>().future;
    return Future.error(error ?? const ViewGoneException());
  },
  retry: noRetry,
);
