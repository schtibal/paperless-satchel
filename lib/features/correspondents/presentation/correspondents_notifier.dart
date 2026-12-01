import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/correspondents/data/correspondents_repository.dart';
import 'package:paperless_satchel/features/correspondents/domain/arrange.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_filter.dart';
import 'package:paperless_satchel/features/correspondents/domain/correspondent_sort.dart';

/// The list of correspondents, and how far it is.
class CorrespondentsState extends Equatable {
  const CorrespondentsState({
    this.shown = const [],
    this.isEmpty = true,
    this.filter = const CorrespondentFilter(),
    this.sort = const CorrespondentSort(),
    this.arrangement = 0,
    this.loading = true,
    this.complete = false,
    this.error,
  });

  /// Those that the filter lets through, in order.
  final List<Correspondent> shown;

  /// Whether none is known, also without the filter.
  final bool isEmpty;

  final CorrespondentFilter filter;
  final CorrespondentSort sort;

  /// Another one for each change of filter or sort.
  final int arrangement;

  /// Whether more is on the way.
  final bool loading;

  /// Whether the whole list has been retrieved, if not necessarily now.
  final bool complete;

  /// Why the last request failed.
  final Object? error;

  CorrespondentsState copyWith({
    List<Correspondent>? shown,
    bool? isEmpty,
    CorrespondentFilter? filter,
    CorrespondentSort? sort,
    int? arrangement,
    bool? loading,
    bool? complete,
    Object? Function()? error,
  }) => CorrespondentsState(
    shown: shown ?? this.shown,
    isEmpty: isEmpty ?? this.isEmpty,
    filter: filter ?? this.filter,
    sort: sort ?? this.sort,
    arrangement: arrangement ?? this.arrangement,
    loading: loading ?? this.loading,
    complete: complete ?? this.complete,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [
    shown,
    isEmpty,
    filter,
    sort,
    arrangement,
    loading,
    complete,
    error,
  ];

  @override
  bool get stringify => false;
}

/// An error while the account is logged out.
final correspondentsRepositoryProvider =
    FutureProvider.family<CorrespondentsRepository, String>((
      ref,
      accountId,
    ) async {
      final client = ref.watch(apiClientProvider(accountId).future);
      final database = ref.watch(accountDatabaseProvider(accountId).future);
      final (first, second) = await (client, database).wait;
      return CorrespondentsRepository(client: first, database: second);
    }, retry: noRetry);

/// The correspondents of the account with an ID, while its page is open.
final correspondentsNotifierProvider = NotifierProvider.autoDispose
    .family<CorrespondentsNotifier, CorrespondentsState, String>(
      CorrespondentsNotifier.new,
    );

class CorrespondentsNotifier extends Notifier<CorrespondentsState> {
  CorrespondentsNotifier(this.accountId);

  final String accountId;

  /// All that are known, by ID.
  final _known = <int, Correspondent>{};

  late Future<CorrespondentsRepository> _repository;
  Completer<void>? _cancel;
  bool _cacheRead = false;
  int? _firstCount;

  @override
  CorrespondentsState build() {
    _repository = ref.watch(correspondentsRepositoryProvider(accountId).future);
    // Nobody may be listening yet.
    _repository.ignore();
    _known.clear();
    _cacheRead = false;
    ref.onDispose(_stop);
    // After another login. The state is not there yet.
    if (_firstCount != null) scheduleMicrotask(_fetchIfMounted);
    return const CorrespondentsState();
  }

  /// Shows what is on the device and retrieves the list, [firstCount] of it
  /// first. Only once.
  void start({required int firstCount}) {
    if (_firstCount != null) return;
    _firstCount = firstCount;
    unawaited(_fetch());
  }

  void filterBy(CorrespondentFilter filter) {
    if (filter != state.filter) _rearrange(state.copyWith(filter: filter));
  }

  void sortBy(CorrespondentSort sort) {
    if (sort != state.sort) _rearrange(state.copyWith(sort: sort));
  }

  void retry() => unawaited(_fetch());

  void _rearrange(CorrespondentsState changed) {
    state = _arranged(changed.copyWith(arrangement: changed.arrangement + 1));
    if (_firstCount != null) unawaited(_fetch());
  }

  void _fetchIfMounted() {
    if (ref.mounted) unawaited(_fetch());
  }

  void _stop() {
    _cancel?.complete();
    _cancel = null;
  }

  /// Takes the place of a fetch that is running.
  Future<void> _fetch() async {
    _stop();
    final cancel = _cancel = Completer<void>();
    state = state.copyWith(loading: true, error: () => null);
    Object? failure;
    try {
      final repository = await _repository;
      if (cancel.isCompleted) return;
      if (!_cacheRead) {
        final cached = await repository.cached();
        if (cancel.isCompleted) return;
        _cacheRead = true;
        for (final item in cached.items) {
          _known[item.id] = item;
        }
        state = _arranged(state.copyWith(complete: cached.complete));
      }
      var complete = false;
      await for (final update in repository.fetch(
        firstCount: _firstCount!,
        sort: state.sort,
        cancel: cancel.future,
      )) {
        if (cancel.isCompleted) return;
        for (final item in update.arrived) {
          _known[item.id] = item;
        }
        if (update.all case final all?) {
          complete = true;
          _known.removeWhere((id, _) => !all.contains(id));
        }
        state = _arranged(state);
      }
      if (cancel.isCompleted) return;
      state = state.copyWith(complete: complete);
    } on Object catch (error) {
      failure = error;
    }
    // Disposed, or another fetch has taken its place.
    if (cancel.isCompleted) return;
    _cancel = null;
    state = state.copyWith(loading: false, error: () => failure);
  }

  CorrespondentsState _arranged(CorrespondentsState state) => state.copyWith(
    shown: arrange(_known.values, filter: state.filter, sort: state.sort),
    isEmpty: _known.isEmpty,
  );
}
