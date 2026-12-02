import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/network/api_errors.dart';
import 'package:paperless_satchel/core/network/whole_list.dart';
import 'package:paperless_satchel/shared/reconnect.dart';

/// A list that is kept on the device, and how far it is.
class WholeListState<T> extends Equatable {
  const WholeListState({
    this.items = const [],
    this.loading = true,
    this.complete = false,
    this.error,
  });

  /// All that are known, in no order.
  final List<T> items;

  /// Whether more is on the way.
  final bool loading;

  /// Whether the whole list has been retrieved, if not necessarily now.
  final bool complete;

  /// Why the last request failed.
  final Object? error;

  WholeListState<T> copyWith({
    List<T>? items,
    bool? loading,
    bool? complete,
    Object? Function()? error,
  }) => WholeListState(
    items: items ?? this.items,
    loading: loading ?? this.loading,
    complete: complete ?? this.complete,
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => [items, loading, complete, error];

  // The items are personal.
  @override
  bool get stringify => false;
}

/// Where a list comes from.
typedef WholeListSource<T> = ({
  Future<CachedList<T>> Function() cached,
  Stream<ListUpdate<T>> Function(Future<void> cancel) fetch,
});

/// Shows what is on the device of a list, and retrieves it while somebody looks.
abstract class WholeListNotifier<T> extends Notifier<WholeListState<T>> {
  /// Watched, so that the list starts again with another one.
  Future<WholeListSource<T>> watchSource();

  int idOf(T item);

  /// All that are known, by ID.
  final _known = <int, T>{};

  late Future<WholeListSource<T>> _source;
  Completer<void>? _cancel;
  bool _cacheRead = false;
  late Reconnect _reconnect;

  @override
  WholeListState<T> build() {
    _source = watchSource();
    // Nobody may be listening yet.
    _source.ignore();
    _known.clear();
    _cacheRead = false;
    final reconnect = _reconnect = Reconnect(
      retry,
      startTimer: ref.read(startTimerProvider),
    );
    ref
      ..onDispose(_stop)
      ..onDispose(reconnect.cancel);
    // The state is not there yet.
    scheduleMicrotask(() {
      if (ref.mounted) unawaited(_fetch());
    });
    return WholeListState<T>();
  }

  void retry() => unawaited(_fetch());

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
      final source = await _source;
      if (cancel.isCompleted) return;
      if (!_cacheRead) {
        final cached = await source.cached();
        if (cancel.isCompleted) return;
        _cacheRead = true;
        _add(cached.items);
        _show(complete: cached.complete);
      }
      var complete = false;
      await for (final update in source.fetch(cancel.future)) {
        if (cancel.isCompleted) return;
        _add(update.arrived);
        if (update.all case final all?) {
          complete = true;
          _known.removeWhere((id, _) => !all.contains(id));
        }
        _show();
      }
      if (cancel.isCompleted) return;
      _show(complete: complete);
    } on NoPermissionException {
      if (cancel.isCompleted) return;
      _known.clear();
      _show(complete: true);
    } on Object catch (error) {
      failure = error;
    }
    // Disposed, or another fetch has taken its place.
    if (cancel.isCompleted) return;
    _cancel = null;
    if (failure == null) {
      _reconnect.succeeded();
    } else {
      _reconnect.failed(failure);
    }
    state = state.copyWith(loading: false, error: () => failure);
  }

  void _add(List<T> items) {
    for (final item in items) {
      _known[idOf(item)] = item;
    }
  }

  void _show({bool? complete}) => state = state.copyWith(
    items: List.unmodifiable(_known.values),
    complete: complete,
  );
}
