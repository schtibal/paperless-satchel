import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/dashboard/data/statistics_repository.dart';
import 'package:paperless_satchel/features/dashboard/domain/statistics.dart';

/// The statistics of an account, as far as they are known.
class StatisticsState extends Equatable {
  const StatisticsState({
    this.statistics,
    this.read = false,
    this.fetched = false,
    this.error,
  });

  /// Null if there are none to show.
  final Statistics? statistics;

  /// Whether what the device has has been read.
  final bool read;

  /// Whether the server has answered since the app started.
  final bool fetched;

  /// Why the server could not be asked the last time.
  final Object? error;

  @override
  List<Object?> get props => [statistics, read, fetched, error];
}

/// An error while the account is logged out.
final statisticsRepositoryProvider =
    FutureProvider.family<StatisticsRepository, String>((ref, accountId) async {
      final client = ref.watch(apiClientProvider(accountId).future);
      final database = ref.watch(accountDatabaseProvider(accountId).future);
      final (first, second) = await (client, database).wait;
      return StatisticsRepository(client: first, database: second);
    }, retry: noRetry);

/// The statistics of the account with an ID: what the device has at once,
/// then what the server has. Kept while the app runs.
final statisticsNotifierProvider =
    NotifierProvider.family<StatisticsNotifier, StatisticsState, String>(
      StatisticsNotifier.new,
    );

class StatisticsNotifier extends Notifier<StatisticsState> {
  StatisticsNotifier(this.accountId);

  final String accountId;

  late Future<StatisticsRepository> _repository;
  bool _disposed = false;
  Future<void>? _running;

  @override
  StatisticsState build() {
    final repository = _repository = ref.watch(
      statisticsRepositoryProvider(accountId).future,
    );
    // Nobody may be listening yet.
    repository.ignore();
    _disposed = false;
    _running = null;
    ref.onDispose(() => _disposed = true);
    // The state is not there yet.
    scheduleMicrotask(() => unawaited(_start()));
    return const StatisticsState();
  }

  Future<void> _start() async {
    Statistics? cached;
    try {
      cached = await (await _repository).cached();
    } on Object {
      // The server has them too.
    }
    if (_disposed) return;
    state = StatisticsState(statistics: cached, read: true);
    await refresh();
  }

  /// Asks the server again. One that is asked for meanwhile is the same.
  Future<void> refresh() =>
      _running ??= _fetch().whenComplete(() => _running = null);

  Future<void> _fetch() async {
    try {
      final statistics = await (await _repository).fetch();
      if (_disposed) return;
      state = StatisticsState(
        statistics: statistics,
        read: true,
        fetched: true,
      );
    } on Object catch (error) {
      if (_disposed) return;
      state = StatisticsState(
        statistics: state.statistics,
        read: true,
        fetched: state.fetched,
        error: error,
      );
    }
  }
}
