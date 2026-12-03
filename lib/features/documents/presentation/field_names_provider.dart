import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:paperless_satchel/core/accounts/account_providers.dart';
import 'package:paperless_satchel/core/network/network_providers.dart';
import 'package:paperless_satchel/core/retry.dart';
import 'package:paperless_satchel/features/documents/data/field_names_repository.dart';
import 'package:paperless_satchel/features/documents/domain/field_names.dart';

/// An error while the account is logged out.
final fieldNamesRepositoryProvider =
    FutureProvider.family<FieldNamesRepository, String>((ref, accountId) async {
      final client = ref.watch(apiClientProvider(accountId).future);
      final database = ref.watch(accountDatabaseProvider(accountId).future);
      final (first, second) = await (client, database).wait;
      return FieldNamesRepository(client: first, database: second);
    }, retry: noRetry);

/// The names that the fields of documents need, of the account with an ID:
/// what the device has at once, then what the server has. Kept while the app
/// runs.
final fieldNamesNotifierProvider =
    NotifierProvider.family<FieldNamesNotifier, FieldNames, String>(
      FieldNamesNotifier.new,
    );

class FieldNamesNotifier extends Notifier<FieldNames> {
  FieldNamesNotifier(this.accountId);

  final String accountId;

  late Future<FieldNamesRepository> _repository;
  bool _disposed = false;

  /// The request that is on the way.
  Future<void>? _running;

  @override
  FieldNames build() {
    final repository = _repository = ref.watch(
      fieldNamesRepositoryProvider(accountId).future,
    );
    // Nobody may be listening yet.
    repository.ignore();
    _disposed = false;
    _running = null;
    ref.onDispose(() => _disposed = true);
    // The state is not there yet.
    scheduleMicrotask(() => unawaited(_start()));
    return const FieldNames();
  }

  Future<void> _start() async {
    try {
      final cached = await (await _repository).cached();
      if (!_disposed && state == const FieldNames()) state = cached;
    } on Object {
      // The server has them too.
    }
    await refresh();
  }

  /// Asks the server again. Completes when it has answered or failed. One that
  /// is asked for meanwhile is the same.
  Future<void> refresh() =>
      _running ??= _fetch().whenComplete(() => _running = null);

  Future<void> _fetch() async {
    try {
      final names = await (await _repository).fetch();
      if (!_disposed) state = names;
    } on Object {
      // What there is stays.
    }
  }
}
